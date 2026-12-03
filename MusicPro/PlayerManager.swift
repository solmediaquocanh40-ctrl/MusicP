import Foundation
import AVFoundation
import AVKit
import MediaPlayer
import UIKit

/// Bo phat nhac trung tam: AVPlayer + phat nen (AVAudioSession .playback)
/// + dieu khien man hinh khoa (MPRemoteCommandCenter / MPNowPlayingInfo).
final class PlayerManager: ObservableObject {
    @Published var currentTrack: Track?
    @Published var queue: [Track] = []
    @Published var queueIndex: Int = -1
    @Published var isPlaying = false
    @Published var isLoading = false
    @Published var currentTime: Double = 0
    @Published var duration: Double = 0
    @Published var repeatMode: RepeatMode = .off
    @Published var shuffle = false
    @Published var videoMode = false
    @Published var sleepMinutes: Int = 0
    @Published var errorMessage: String?
    @Published var miniPlayerHidden = false

    let avPlayer = AVPlayer()

    /// Lop video dung chung: PlayerView hien lop nay, PiP cung gan vao lop nay.
    let videoLayer = AVPlayerLayer()
    @Published var pipSupported = false

    var settings: SettingsStore?
    var onTrackStarted: ((Track) -> Void)?

    private var timeObserver: Any?
    private var endObserver: NSObjectProtocol?
    private var failObserver: NSObjectProtocol?
    private var backgroundObservers: [NSObjectProtocol] = []
    private var statusObservation: NSKeyValueObservation?
    private var itemStatusObservation: NSKeyValueObservation?
    private var pipController: AVPictureInPictureController?
    private let pipDelegateProxy = PiPDelegateProxy()
    private var sleepEndDate: Date?
    private var consecutiveFailures = 0
    private var artworkTrackId: String = ""
    private var artworkImage: UIImage?

    init() {
        AppLogger.shared.startSession()
        videoLayer.player = avPlayer
        videoLayer.videoGravity = .resizeAspect
        setupAudioSession()
        setupRemoteCommands()
        setupObservers()
        setupBackgroundObservers()
        setupPiP()
    }

    deinit {
        if let timeObserver = timeObserver { avPlayer.removeTimeObserver(timeObserver) }
        if let endObserver = endObserver { NotificationCenter.default.removeObserver(endObserver) }
    }

    // MARK: - Setup

    private func setupAudioSession() {
        let session = AVAudioSession.sharedInstance()
        try? session.setCategory(.playback, mode: .default, options: [])
        try? session.setActive(true)
    }

    private func setupObservers() {
        statusObservation = avPlayer.observe(\.timeControlStatus, options: [.new]) { [weak self] player, _ in
            DispatchQueue.main.async {
                guard let self = self else { return }
                self.isPlaying = player.timeControlStatus == .playing
                self.isLoading = player.timeControlStatus == .waitingToPlayAtSpecifiedRate
                self.updateNowPlayingInfo()
            }
        }
        let interval = CMTime(seconds: 0.5, preferredTimescale: 600)
        timeObserver = avPlayer.addPeriodicTimeObserver(forInterval: interval, queue: .main) { [weak self] time in
            guard let self = self else { return }
            if time.isValid && !time.isIndefinite {
                self.currentTime = CMTimeGetSeconds(time)
            }
            if let itemDuration = self.avPlayer.currentItem?.duration,
               itemDuration.isValid && !itemDuration.isIndefinite {
                self.duration = CMTimeGetSeconds(itemDuration)
            }
            if let end = self.sleepEndDate, Date() >= end {
                self.sleepEndDate = nil
                self.sleepMinutes = 0
                self.pause()
            }
        }
        endObserver = NotificationCenter.default.addObserver(
            forName: .AVPlayerItemDidPlayToEndTime, object: nil, queue: .main) { [weak self] note in
            guard let self = self else { return }
            if let item = note.object as? AVPlayerItem, item !== self.avPlayer.currentItem { return }
            self.handleTrackEnded()
        }
        failObserver = NotificationCenter.default.addObserver(
            forName: .AVPlayerItemFailedToPlayToEndTime, object: nil, queue: .main) { [weak self] note in
            guard let self = self else { return }
            if let item = note.object as? AVPlayerItem, item !== self.avPlayer.currentItem { return }
            let error = note.userInfo?[AVPlayerItemFailedToPlayToEndTimeErrorKey] as? NSError
            AppLogger.shared.log("PLAYER lỗi phát giữa chừng: \(error?.localizedDescription ?? "?") (code \(error?.code ?? 0))")
            self.isLoading = false
            self.errorMessage = "Lỗi phát giữa chừng: \(error?.localizedDescription ?? "không rõ")"
        }
    }

    /// Phat nen la cong tac that (mac dinh TAT theo yeu cau cua anh):
    /// tat thi khoa man hinh / thoat ra man hinh chinh la dung nhac.
    /// Ban 1.0.2: ghi log MOI su kien vao nen / vao lai / gian doan am thanh
    /// kem trang thai cong tac, de lan test sau co bang chung ro rang.
    private func setupBackgroundObservers() {
        let names: [NSNotification.Name] = [
            UIApplication.didEnterBackgroundNotification,
            UIApplication.protectedDataWillBecomeUnavailableNotification
        ]
        for name in names {
            let token = NotificationCenter.default.addObserver(
                forName: name, object: nil, queue: .main) { [weak self] _ in
                guard let self = self else { return }
                let bgOn = self.settings?.backgroundPlay ?? false
                AppLogger.shared.log("APP vào nền (\(name.rawValue)): phát nền=\(bgOn ? "BẬT" : "TẮT") đang phát=\(self.isPlaying) → \(bgOn ? "giữ phát" : "dừng nhạc")")
                if self.settings?.backgroundPlay == false && self.isPlaying {
                    self.pause()
                }
            }
            backgroundObservers.append(token)
        }
        let fgToken = NotificationCenter.default.addObserver(
            forName: UIApplication.willEnterForegroundNotification, object: nil, queue: .main) { [weak self] _ in
                guard let self = self else { return }
                AppLogger.shared.log("APP vào lại foreground: đang phát=\(self.isPlaying)")
            }
        backgroundObservers.append(fgToken)
        let audioToken = NotificationCenter.default.addObserver(
            forName: AVAudioSession.interruptionNotification, object: nil, queue: .main) { note in
            if let raw = note.userInfo?[AVAudioSessionInterruptionTypeKey] as? UInt,
               let type = AVAudioSession.InterruptionType(rawValue: raw) {
                AppLogger.shared.log("AUDIO SESSION gián đoạn: \(type == .began ? "bắt đầu (began)" : "kết thúc (ended)")")
            }
        }
        backgroundObservers.append(audioToken)
    }

    // MARK: - PiP (thu nho video)

    private func setupPiP() {
        guard AVPictureInPictureController.isPictureInPictureSupported() else {
            pipSupported = false
            AppLogger.shared.log("PiP: máy không hỗ trợ Picture in Picture")
            return
        }
        let controller = AVPictureInPictureController(playerLayer: videoLayer)
        pipController = controller
        controller?.delegate = pipDelegateProxy
        if #available(iOS 14.2, *) {
            controller?.canStartPictureInPictureAutomaticallyFromInline = true
        }
        pipSupported = controller != nil
        AppLogger.shared.log("PiP: sẵn sàng=\(pipSupported)")
    }

    func togglePiP() {
        guard let controller = pipController else {
            AppLogger.shared.log("PiP: không khả dụng (chưa có controller)")
            return
        }
        if controller.isPictureInPictureActive {
            controller.stopPictureInPicture()
        } else {
            controller.startPictureInPicture()
        }
    }

    /// Theo doi trang thai tai cua item moi: item loi (vd dinh dang AVPlayer
    /// khong doc duoc) chet o trang thai .failed ma ban truoc khong ai quan
    /// sat nen khong co dong log nao -> gio ghi log + bao loi len giao dien.
    private func observeItemStatus(_ item: AVPlayerItem) {
        itemStatusObservation?.invalidate()
        itemStatusObservation = item.observe(\.status, options: [.new]) { [weak self] item, _ in
            guard item.status == .failed else { return }
            let message = item.error?.localizedDescription ?? "không rõ"
            DispatchQueue.main.async {
                guard let self = self else { return }
                AppLogger.shared.log("PLAYER item lỗi tải: \(message)")
                self.isLoading = false
                self.errorMessage = "Không tải được bài này: \(message)"
            }
        }
    }

    private func setupRemoteCommands() {
        let center = MPRemoteCommandCenter.shared()
        center.playCommand.addTarget { [weak self] _ in
            self?.play()
            return .success
        }
        center.pauseCommand.addTarget { [weak self] _ in
            self?.pause()
            return .success
        }
        center.togglePlayPauseCommand.addTarget { [weak self] _ in
            self?.togglePlayPause()
            return .success
        }
        center.nextTrackCommand.addTarget { [weak self] _ in
            self?.next(manual: true)
            return .success
        }
        center.previousTrackCommand.addTarget { [weak self] _ in
            self?.previous()
            return .success
        }
        center.changePlaybackPositionCommand.addTarget { [weak self] event in
            if let positionEvent = event as? MPChangePlaybackPositionCommandEvent {
                self?.seek(to: positionEvent.positionTime)
                return .success
            }
            return .commandFailed
        }
    }

    // MARK: - Queue & loading

    func play(track: Track, in newQueue: [Track]) {
        queue = newQueue
        queueIndex = newQueue.firstIndex(where: { $0.id == track.id }) ?? 0
        consecutiveFailures = 0
        loadCurrent()
    }

    func playAt(index: Int) {
        guard index >= 0 && index < queue.count else { return }
        queueIndex = index
        consecutiveFailures = 0
        loadCurrent()
    }

    private func loadCurrent(videoOverride: Bool? = nil, keepTime: Double = 0) {
        guard queueIndex >= 0 && queueIndex < queue.count else { return }
        let track = queue[queueIndex]
        currentTrack = track
        miniPlayerHidden = false
        errorMessage = nil
        isLoading = true
        currentTime = keepTime
        duration = Double(track.duration)
        AppLogger.shared.log("PLAYER chọn bài: \"\(track.title)\" - \(track.artist) [\(track.id)]")

        let wantVideo = videoOverride ?? !(settings?.videoDefaultOff ?? true)
        Innertube.shared.streamURL(videoId: track.id, wantVideo: wantVideo) { [weak self] result in
            DispatchQueue.main.async {
                guard let self = self else { return }
                // Bai da doi trong luc cho link thi bo ket qua nay
                if self.currentTrack?.id != track.id { return }
                switch result {
                case .failure(let error):
                    self.consecutiveFailures += 1
                    AppLogger.shared.log("PLAYER không phát được \"\(track.title)\": \(error.localizedDescription)")
                    if self.consecutiveFailures < self.queue.count && self.queue.count > 1 {
                        self.errorMessage = "Không phát được \"\(track.title)\", đã chuyển bài kế tiếp"
                        self.queueIndex = (self.queueIndex + 1) % self.queue.count
                        self.loadCurrent()
                    } else {
                        self.isLoading = false
                        self.errorMessage = error.localizedDescription
                    }
                case .success(let picked):
                    self.consecutiveFailures = 0
                    self.videoMode = picked.isVideo
                    AppLogger.shared.log("PLAYER bắt đầu phát qua \(picked.source), isVideo=\(picked.isVideo)")
                    let asset = AVURLAsset(url: picked.url, options: [
                        "AVURLAssetHTTPHeaderFieldsKey": [
                            "User-Agent": "Mozilla/5.0 (iPhone; CPU iPhone OS 16_3 like Mac OS X) AppleWebKit/605.1.15"
                        ]
                    ])
                    let item = AVPlayerItem(asset: asset)
                    self.avPlayer.replaceCurrentItem(with: item)
                    self.observeItemStatus(item)
                    if keepTime > 0 {
                        self.avPlayer.seek(to: CMTime(seconds: keepTime, preferredTimescale: 600))
                    }
                    let session = AVAudioSession.sharedInstance()
                    try? session.setCategory(.playback, mode: .default, options: [])
                    try? session.setActive(true)
                    self.avPlayer.play()
                    self.onTrackStarted?(track)
                    self.fetchArtwork(for: track)
                    self.updateNowPlayingInfo()
                }
            }
        }
    }

    // MARK: - Transport

    func play() {
        // Khang dinh lai category + active moi lan phat: session co the bi
        // app khac / gian doan lam roi trang thai trong luc dung.
        let session = AVAudioSession.sharedInstance()
        try? session.setCategory(.playback, mode: .default, options: [])
        try? session.setActive(true)
        avPlayer.play()
    }

    func pause() {
        avPlayer.pause()
    }

    func togglePlayPause() {
        if avPlayer.currentItem == nil, currentTrack != nil {
            loadCurrent()
        } else if isPlaying {
            pause()
        } else {
            play()
        }
    }

    func next(manual: Bool) {
        guard !queue.isEmpty else { return }
        if shuffle && queue.count > 1 {
            var candidate = queueIndex
            while candidate == queueIndex {
                candidate = Int.random(in: 0..<queue.count)
            }
            queueIndex = candidate
        } else {
            queueIndex = (queueIndex + 1) % queue.count
        }
        loadCurrent()
    }

    func previous() {
        guard !queue.isEmpty else { return }
        if currentTime > 3 {
            seek(to: 0)
            return
        }
        queueIndex = (queueIndex - 1 + queue.count) % queue.count
        loadCurrent()
    }

    private func handleTrackEnded() {
        switch repeatMode {
        case .one:
            seek(to: 0)
            play()
        case .all:
            next(manual: false)
        case .off:
            let isLast: Bool
            if shuffle {
                isLast = false
            } else {
                isLast = queueIndex >= queue.count - 1
            }
            if isLast {
                seek(to: 0)
                pause()
            } else {
                next(manual: false)
            }
        }
    }

    func seek(to seconds: Double) {
        let target = CMTime(seconds: max(0, seconds), preferredTimescale: 600)
        avPlayer.seek(to: target, toleranceBefore: .zero, toleranceAfter: .zero)
        currentTime = seconds
    }

    // MARK: - Modes

    func cycleRepeat() {
        repeatMode.cycle()
    }

    func toggleShuffle() {
        shuffle.toggle()
    }

    /// Doi che do video ngay trong luc phat (giu nguyen vi tri bai).
    func setVideoMode(_ enabled: Bool) {
        guard enabled != videoMode, currentTrack != nil else { return }
        loadCurrent(videoOverride: enabled, keepTime: currentTime)
    }

    func setSleepTimer(minutes: Int) {
        sleepMinutes = minutes
        if minutes > 0 {
            sleepEndDate = Date().addingTimeInterval(Double(minutes) * 60)
        } else {
            sleepEndDate = nil
        }
        AppLogger.shared.log("PLAYER hẹn giờ tắt nhạc: \(minutes) phút")
    }

    /// Tat han trinh phat (nut X o mini player): dung nhac + xoa bai dang chon.
    func stopAndClear() {
        itemStatusObservation?.invalidate()
        itemStatusObservation = nil
        avPlayer.pause()
        avPlayer.replaceCurrentItem(with: nil)
        currentTrack = nil
        queue = []
        queueIndex = -1
        isPlaying = false
        isLoading = false
        currentTime = 0
        duration = 0
        errorMessage = nil
        miniPlayerHidden = false
        MPNowPlayingInfoCenter.default().nowPlayingInfo = nil
        AppLogger.shared.log("PLAYER đã tắt hẳn (nút X)")
    }

    // MARK: - Now Playing (man hinh khoa / Control Center)

    private func fetchArtwork(for track: Track) {
        artworkTrackId = track.id
        artworkImage = nil
        guard let url = URL(string: track.thumbnailURL) else { return }
        URLSession.shared.dataTask(with: url) { [weak self] data, _, _ in
            guard let self = self, self.artworkTrackId == track.id,
                  let data = data, let image = UIImage(data: data) else { return }
            DispatchQueue.main.async {
                self.artworkImage = image
                self.updateNowPlayingInfo()
            }
        }.resume()
    }

    private func updateNowPlayingInfo() {
        guard let track = currentTrack else {
            MPNowPlayingInfoCenter.default().nowPlayingInfo = nil
            return
        }
        var info: [String: Any] = [:]
        info[MPMediaItemPropertyTitle] = track.title
        info[MPMediaItemPropertyArtist] = track.artist
        info[MPMediaItemPropertyAlbumTitle] = "Music Pro"
        info[MPNowPlayingInfoPropertyElapsedPlaybackTime] = currentTime
        info[MPMediaItemPropertyPlaybackDuration] = duration > 0 ? duration : Double(track.duration)
        info[MPNowPlayingInfoPropertyPlaybackRate] = isPlaying ? 1.0 : 0.0
        if let image = artworkImage {
            info[MPMediaItemPropertyArtwork] = MPMediaItemArtwork(boundsSize: image.size) { _ in image }
        }
        MPNowPlayingInfoCenter.default().nowPlayingInfo = info
    }
}

/// Delegate cho PiP tach rieng (PlayerManager khong phai NSObject):
/// chi viec ghi log cac moc bat dau / dung / loi cua PiP.
private final class PiPDelegateProxy: NSObject, AVPictureInPictureControllerDelegate {
    func pictureInPictureControllerWillStartPictureInPicture(_ pictureInPictureController: AVPictureInPictureController) {
        AppLogger.shared.log("PiP: bắt đầu thu nhỏ video")
    }

    func pictureInPictureControllerDidStopPictureInPicture(_ pictureInPictureController: AVPictureInPictureController) {
        AppLogger.shared.log("PiP: đã dừng thu nhỏ video")
    }

    func pictureInPictureController(_ pictureInPictureController: AVPictureInPictureController,
                                    failedToStartPictureInPictureWithError error: Error) {
        AppLogger.shared.log("PiP: lỗi khởi động: \(error.localizedDescription)")
    }
}
