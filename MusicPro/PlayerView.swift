import SwiftUI
import AVKit

/// Trinh phat mo to (lop phu, khong phai tab): dia xoay khi dang phat,
/// che do video thay dia bang khung hinh, du nut nhu thiet ke da duyet.
struct PlayerView: View {
    @EnvironmentObject var player: PlayerManager
    @EnvironmentObject var library: LibraryStore
    @EnvironmentObject var settings: SettingsStore
    @Environment(\.presentationMode) var presentationMode

    @State private var angle: Double = 0
    @State private var seekValue: Double = 0
    @State private var isSeeking = false
    @State private var showPicker = false
    @State private var showSleepSheet = false
    @State private var showShare = false

    private let spinTimer = Timer.publish(every: 0.05, on: .main, in: .common).autoconnect()
    private let sleepChoices = [5, 10, 15, 30, 45, 60]

    var body: some View {
        ZStack {
            settings.theme.gradient
                .edgesIgnoringSafeArea(.all)

            if let track = player.currentTrack {
                VStack(spacing: 0) {
                    topBar
                        .simultaneousGesture(
                            DragGesture(minimumDistance: 20)
                                .onEnded { value in
                                    // Vuot xuong o vung thanh tren: thu nho trinh phat ve mini
                                    if value.translation.height > 70 && abs(value.translation.width) < 60 {
                                        presentationMode.wrappedValue.dismiss()
                                    }
                                }
                        )
                    if let message = player.errorMessage {
                        Text(message)
                            .font(.system(size: 12.5, weight: .semibold))
                            .foregroundColor(Color.white)
                            .padding(.horizontal, 12)
                            .padding(.vertical, 7)
                            .background(Color.red.opacity(0.75))
                            .cornerRadius(10)
                            .padding(.top, 6)
                            .padding(.horizontal, 20)
                    }
                    Spacer(minLength: 10)
                    if player.videoMode {
                        ZStack(alignment: .topTrailing) {
                            VideoLayerView(player: player.avPlayer,
                                           onLayerReady: { layer in player.registerVideoLayer(layer) })
                                .frame(height: 216)
                                .background(Color.black)
                                .cornerRadius(14)
                            if player.videoMode && player.pipSupported {
                                Button(action: { player.togglePiP() }) {
                                    Image(systemName: "pip.enter")
                                        .font(.system(size: 15, weight: .semibold))
                                        .foregroundColor(Color.white)
                                        .frame(width: 34, height: 34)
                                        .background(Color.black.opacity(0.45))
                                        .clipShape(Circle())
                                }
                                .buttonStyle(PlainButtonStyle())
                                .padding(10)
                            }
                        }
                        .padding(.horizontal, 22)
                    } else {
                        discView(track: track)
                    }
                    Text(player.videoMode ? "Đang xem video • Bấm nút Video để chỉ nghe tiếng" : "Đĩa quay khi đang phát • Dừng khi tạm dừng")
                        .font(.system(size: 11.5, weight: .medium))
                        .foregroundColor(Color.white.opacity(0.65))
                        .padding(.top, 16)
                    Text(track.title)
                        .font(.system(size: 21, weight: .bold))
                        .foregroundColor(Color.white)
                        .multilineTextAlignment(.center)
                        .lineLimit(2)
                        .padding(.horizontal, 28)
                        .padding(.top, 10)
                    Text(track.artist)
                        .font(.system(size: 14))
                        .foregroundColor(Color.white.opacity(0.75))
                        .lineLimit(1)
                        .padding(.top, 4)
                    progressView
                        .padding(.top, 20)
                        .padding(.horizontal, 30)
                    controlsRow
                        .padding(.top, 14)
                        .padding(.horizontal, 30)
                    secondaryRow(track: track)
                        .padding(.top, 20)
                    Spacer(minLength: 6)
                }
            } else {
                VStack(spacing: 12) {
                    Text("Chưa chọn bài nào")
                        .foregroundColor(Color.white)
                        .font(.system(size: 16, weight: .semibold))
                    Button("Đóng") { presentationMode.wrappedValue.dismiss() }
                        .foregroundColor(Color.white)
                }
            }
        }
        .onReceive(spinTimer) { _ in
            if player.isPlaying && !player.videoMode {
                angle += 1.5 // 360 do / 12 giay
                if angle >= 360 { angle -= 360 }
            }
        }
        .onReceive(player.$currentTime) { value in
            if !isSeeking { seekValue = value }
        }
        .onAppear { seekValue = player.currentTime }
        .actionSheet(isPresented: $showSleepSheet) { sleepActionSheet }
        .sheet(isPresented: $showPicker) {
            if let track = player.currentTrack {
                PlaylistPickerView(track: track).environmentObject(library)
            }
        }
        .sheet(isPresented: $showShare) {
            if let track = player.currentTrack {
                ShareSheet(items: [
                    "Nghe bài này: \(track.title) - \(track.artist)",
                    URL(string: "https://www.youtube.com/watch?v=\(track.id)") as Any
                ])
            }
        }
    }

    // MARK: - Top bar

    private var topBar: some View {
        HStack {
            Button(action: { presentationMode.wrappedValue.dismiss() }) {
                Image(systemName: "chevron.down")
                    .font(.system(size: 16, weight: .bold))
                    .foregroundColor(Color.white)
                    .frame(width: 38, height: 38)
                    .background(Color.white.opacity(0.15))
                    .clipShape(Circle())
            }
            .buttonStyle(PlainButtonStyle())
            Spacer()
            VStack(spacing: 3) {
                Text("ĐANG PHÁT")
                    .font(.system(size: 11, weight: .bold))
                    .foregroundColor(Color.white.opacity(0.75))
                if !player.queue.isEmpty && player.queueIndex >= 0 {
                    Text("Bài \(player.queueIndex + 1)/\(player.queue.count)")
                        .font(.system(size: 11.5))
                        .foregroundColor(Color.white.opacity(0.6))
                }
            }
            Spacer()
            Button(action: { showSleepSheet = true }) {
                ZStack {
                    Image(systemName: "clock")
                        .font(.system(size: 16, weight: .bold))
                        .foregroundColor(Color.white)
                        .frame(width: 38, height: 38)
                        .background(Color.white.opacity(0.15))
                        .clipShape(Circle())
                    if player.sleepMinutes > 0 {
                        Text("\(player.sleepMinutes)")
                            .font(.system(size: 9, weight: .bold))
                            .foregroundColor(Color(red: 0.365, green: 0.129, blue: 0.714))
                            .padding(.horizontal, 4)
                            .padding(.vertical, 1)
                            .background(Color.white)
                            .cornerRadius(6)
                            .offset(x: 13, y: -13)
                    }
                }
            }
            .buttonStyle(PlainButtonStyle())
        }
        .padding(.horizontal, 18)
        .padding(.top, 14)
    }

    private var sleepActionSheet: ActionSheet {
        var buttons: [ActionSheet.Button] = sleepChoices.map { minutes in
            .default(Text("\(minutes) phút")) { player.setSleepTimer(minutes: minutes) }
        }
        buttons.append(.default(Text("Tắt hẹn giờ")) { player.setSleepTimer(minutes: 0) })
        buttons.append(.cancel(Text("Huỷ")))
        return ActionSheet(title: Text("Hẹn giờ tắt nhạc"), buttons: buttons)
    }

    // MARK: - Disc

    private func discView(track: Track) -> some View {
        ZStack {
            Circle()
                .fill(Color(red: 0.055, green: 0.040, blue: 0.105))
                .frame(width: 272, height: 272)
                .shadow(color: Color.black.opacity(0.45), radius: 18, x: 0, y: 12)
            ForEach([248, 228, 208], id: \.self) { size in
                Circle()
                    .stroke(Color.white.opacity(0.07), lineWidth: 1)
                    .frame(width: CGFloat(size), height: CGFloat(size))
            }
            RemoteImage(urlString: track.thumbnailURL)
                .frame(width: 198, height: 198)
                .clipShape(Circle())
                .rotationEffect(.degrees(angle))
            Circle()
                .fill(Color(red: 0.090, green: 0.060, blue: 0.190))
                .frame(width: 56, height: 56)
                .overlay(Circle().stroke(Color.white, lineWidth: 2))
            Circle()
                .fill(Color.white)
                .frame(width: 13, height: 13)
            if player.isLoading {
                ProgressView()
                    .progressViewStyle(CircularProgressViewStyle(tint: Color.white))
                    .scaleEffect(1.4)
            }
        }
    }

    // MARK: - Progress

    private var progressView: some View {
        VStack(spacing: 5) {
            Slider(value: $seekValue, in: 0...max(player.duration, 1), onEditingChanged: { editing in
                isSeeking = editing
                if !editing {
                    player.seek(to: seekValue)
                }
            })
            .accentColor(Color.white)
            HStack {
                Text(formatTime(seekValue))
                Spacer()
                Text(formatTime(player.duration))
            }
            .font(.system(size: 11.5, weight: .medium))
            .foregroundColor(Color.white.opacity(0.7))
        }
    }

    private func formatTime(_ seconds: Double) -> String {
        if seconds.isNaN || seconds.isInfinite || seconds < 0 { return "0:00" }
        let total = Int(seconds)
        return String(format: "%d:%02d", total / 60, total % 60)
    }

    // MARK: - Controls

    private var controlsRow: some View {
        HStack(alignment: .top) {
            VStack(spacing: 3) {
                Button(action: { player.toggleShuffle() }) {
                    Image(systemName: "shuffle")
                        .font(.system(size: 19, weight: .semibold))
                        .foregroundColor(player.shuffle ? Color.white : Color.white.opacity(0.55))
                        .frame(width: 40, height: 40)
                }
                .buttonStyle(PlainButtonStyle())
                Text("Trộn")
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundColor(Color.white.opacity(0.75))
            }
            Spacer()
            Button(action: { player.previous() }) {
                Image(systemName: "backward.end.fill")
                    .font(.system(size: 25))
                    .foregroundColor(Color.white)
                    .frame(width: 44, height: 44)
            }
            .buttonStyle(PlainButtonStyle())
            Spacer()
            Button(action: { player.togglePlayPause() }) {
                Image(systemName: player.isLoading ? "hourglass" : (player.isPlaying ? "pause.fill" : "play.fill"))
                    .font(.system(size: 26, weight: .bold))
                    .foregroundColor(settings.theme.bottom)
                    .frame(width: 66, height: 66)
                    .background(Color.white)
                    .clipShape(Circle())
                    .shadow(color: Color.black.opacity(0.3), radius: 8, x: 0, y: 4)
            }
            .buttonStyle(PlainButtonStyle())
            Spacer()
            Button(action: { player.next(manual: true) }) {
                Image(systemName: "forward.end.fill")
                    .font(.system(size: 25))
                    .foregroundColor(Color.white)
                    .frame(width: 44, height: 44)
            }
            .buttonStyle(PlainButtonStyle())
            Spacer()
            VStack(spacing: 3) {
                Button(action: { player.cycleRepeat() }) {
                    Image(systemName: player.repeatMode == .one ? "repeat.1" : "repeat")
                        .font(.system(size: 19, weight: .semibold))
                        .foregroundColor(player.repeatMode == .off ? Color.white.opacity(0.55) : Color.white)
                        .frame(width: 40, height: 40)
                }
                .buttonStyle(PlainButtonStyle())
                Text("Lặp lại")
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundColor(Color.white.opacity(0.75))
            }
        }
    }

    private func secondaryRow(track: Track) -> some View {
        HStack {
            secondaryButton(
                icon: library.isFavorite(track) ? "heart.fill" : "heart",
                iconColor: library.isFavorite(track) ? Color(red: 0.957, green: 0.447, blue: 0.714) : Color.white,
                label: "Yêu thích"
            ) { library.toggleFavorite(track) }
            Spacer()
            secondaryButton(icon: "plus.circle", iconColor: Color.white, label: "Thêm vào list") {
                showPicker = true
            }
            Spacer()
            secondaryButton(
                icon: player.videoMode ? "video.fill" : "video.slash.fill",
                iconColor: Color.white,
                label: player.videoMode ? "Đang có hình" : "Video đang tắt"
            ) { player.setVideoMode(!player.videoMode) }
            Spacer()
            secondaryButton(icon: "square.and.arrow.up", iconColor: Color.white, label: "Chia sẻ") {
                showShare = true
            }
        }
        .padding(.horizontal, 34)
    }

    private func secondaryButton(icon: String, iconColor: Color, label: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(spacing: 5) {
                Image(systemName: icon)
                    .font(.system(size: 21))
                    .foregroundColor(iconColor)
                    .frame(width: 40, height: 30)
                Text(label)
                    .font(.system(size: 10.5, weight: .medium))
                    .foregroundColor(Color.white.opacity(0.8))
            }
            .frame(width: 76)
        }
        .buttonStyle(PlainButtonStyle())
    }
}
