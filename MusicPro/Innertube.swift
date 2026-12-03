import Foundation

/// Client lay nhac tu YouTube: tim kiem + goi y (Innertube YouTube Music),
/// lay link phat qua NHIEU duong du phong (6 client Innertube -> Piped ->
/// Invidious). Moi lan thu deu ghi log chi tiet (client nao, trang thai
/// phat, ly do bi chan, so dinh dang co link) vao MusicPro.log de gui loi.
/// Khong can dang nhap, khong can API key ca nhan.
final class Innertube {
    static let shared = Innertube()

    private let webKey = "AIzaSyC9XL3ZjWddXya6X74dJoCTL-WEYFDNX30"    // WEB_REMIX (YouTube Music web)
    private let androidKey = "AIzaSyA8eiZmM1FaDVjRy-df2KTyQ_vz_yYM39w"  // ANDROID / ANDROID_VR
    private let iosKey = "AIzaSyB-63vPrdThhKuerbB2N_l7Kwwcxj6yUAc"      // IOS
    private let mainKey = "AIzaSyAO_FJ2SlqU8Q4STEHLGCilw_Y9_11qcW8"     // WEB nhung (www.youtube.com)

    private let session: URLSession = {
        let config = URLSessionConfiguration.default
        config.timeoutIntervalForRequest = 25
        return URLSession(configuration: config)
    }()

    private let webUA = "Mozilla/5.0 (iPhone; CPU iPhone OS 16_3 like Mac OS X) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/16.3 Mobile/15E148 Safari/604.1"
    private let desktopUA = "Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/126.0.0.0 Safari/537.36"

    private func log(_ message: String) {
        AppLogger.shared.log(message)
    }

    // MARK: - HTTP helpers

    private func postJSON(urlString: String, body: [String: Any], userAgent: String, tag: String,
                          completion: @escaping (Result<[String: Any], NSError>) -> Void) {
        guard let url = URL(string: urlString) else {
            completion(.failure(NSError(domain: "Innertube", code: -1,
                                        userInfo: [NSLocalizedDescriptionKey: "URL không hợp lệ"])))
            return
        }
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue(userAgent, forHTTPHeaderField: "User-Agent")
        request.httpBody = try? JSONSerialization.data(withJSONObject: body, options: [])
        session.dataTask(with: request) { [weak self] data, response, error in
            let httpCode = (response as? HTTPURLResponse)?.statusCode ?? 0
            if let error = error {
                self?.log("\(tag): lỗi mạng HTTP \(httpCode) - \(error.localizedDescription)")
                completion(.failure(error as NSError))
                return
            }
            guard let data = data,
                  let object = try? JSONSerialization.jsonObject(with: data, options: []),
                  let dict = object as? [String: Any] else {
                self?.log("\(tag): HTTP \(httpCode) nhưng phản hồi không phải JSON")
                completion(.failure(NSError(domain: "Innertube", code: -2,
                                            userInfo: [NSLocalizedDescriptionKey: "Phản hồi không đọc được"])))
                return
            }
            completion(.success(dict))
        }.resume()
    }

    private func getJSON(urlString: String, userAgent: String, tag: String,
                         completion: @escaping (Result<Any, NSError>) -> Void) {
        guard let url = URL(string: urlString) else {
            completion(.failure(NSError(domain: "Innertube", code: -1,
                                        userInfo: [NSLocalizedDescriptionKey: "URL không hợp lệ"])))
            return
        }
        var request = URLRequest(url: url)
        request.setValue(userAgent, forHTTPHeaderField: "User-Agent")
        session.dataTask(with: request) { [weak self] data, response, error in
            let httpCode = (response as? HTTPURLResponse)?.statusCode ?? 0
            if let error = error {
                self?.log("\(tag): lỗi mạng HTTP \(httpCode) - \(error.localizedDescription)")
                completion(.failure(error as NSError))
                return
            }
            guard let data = data,
                  let object = try? JSONSerialization.jsonObject(with: data, options: []) else {
                self?.log("\(tag): HTTP \(httpCode) nhưng phản hồi không phải JSON")
                completion(.failure(NSError(domain: "Innertube", code: -2,
                                            userInfo: [NSLocalizedDescriptionKey: "Phản hồi không đọc được"])))
                return
            }
            completion(.success(object))
        }.resume()
    }

    private func webContext() -> [String: Any] {
        ["context": ["client": [
            "clientName": "WEB_REMIX",
            "clientVersion": "1.20241127.01.00",
            "hl": "vi",
            "gl": "VN"
        ]]]
    }

    // MARK: - JSON digging helpers

    private func dig(_ dict: [String: Any]?, _ path: [String]) -> Any? {
        var current: Any? = dict
        for key in path {
            current = (current as? [String: Any])?[key]
            if current == nil { return nil }
        }
        return current
    }

    private func findDict(forKey key: String, in value: Any) -> [String: Any]? {
        if let dict = value as? [String: Any] {
            if let child = dict[key] as? [String: Any] { return child }
            for sub in dict.values {
                if let found = findDict(forKey: key, in: sub) { return found }
            }
        } else if let array = value as? [Any] {
            for sub in array {
                if let found = findDict(forKey: key, in: sub) { return found }
            }
        }
        return nil
    }

    private func findAllDicts(forKey key: String, in value: Any, into result: inout [[String: Any]]) {
        if let dict = value as? [String: Any] {
            if let child = dict[key] as? [String: Any] { result.append(child) }
            for sub in dict.values { findAllDicts(forKey: key, in: sub, into: &result) }
        } else if let array = value as? [Any] {
            for sub in array { findAllDicts(forKey: key, in: sub, into: &result) }
        }
    }

    // MARK: - Item parsing

    private func parseDurationText(_ text: String) -> Int {
        let parts = text.split(separator: ":").map { Int($0) ?? 0 }
        if parts.count == 2 { return parts[0] * 60 + parts[1] }
        if parts.count == 3 { return parts[0] * 3600 + parts[1] * 60 + parts[2] }
        return 0
    }

    private func isTimeText(_ text: String) -> Bool {
        let t = text.trimmingCharacters(in: .whitespaces)
        if t.isEmpty || !t.contains(":") { return false }
        return t.allSatisfy { $0.isNumber || $0 == ":" }
    }

    private func parseSongItem(_ renderer: [String: Any]) -> Track? {
        guard let flexColumns = renderer["flexColumns"] as? [[String: Any]],
              flexColumns.count >= 1 else { return nil }

        func runs(of column: [String: Any]) -> [[String: Any]] {
            dig(column, ["musicResponsiveListItemFlexColumnRenderer", "text", "runs"]) as? [[String: Any]] ?? []
        }

        let titleRuns = runs(of: flexColumns[0])
        guard let firstRun = titleRuns.first,
              let title = firstRun["text"] as? String,
              let videoId = dig(firstRun, ["navigationEndpoint", "watchEndpoint", "videoId"]) as? String
        else { return nil }

        var artist = ""
        var duration = 0
        if flexColumns.count >= 2 {
            let infoRuns = runs(of: flexColumns[1])
            let texts = infoRuns.compactMap { $0["text"] as? String }
            for text in texts where isTimeText(text) {
                duration = parseDurationText(text)
            }
            let meaningful = texts.filter {
                let t = $0.trimmingCharacters(in: .whitespaces)
                return !t.isEmpty && t != "•" && !isTimeText($0)
            }
            artist = meaningful.first ?? ""
        }

        var thumbnail = ""
        if let thumbs = dig(renderer, ["thumbnail", "musicThumbnailRenderer", "thumbnail", "thumbnails"]) as? [[String: Any]],
           let last = thumbs.last, let url = last["url"] as? String {
            thumbnail = url
                .replacingOccurrences(of: "w60-h60", with: "w540-h540")
                .replacingOccurrences(of: "w120-h120", with: "w540-h540")
        }

        return Track(id: videoId, title: title, artist: artist, duration: duration, thumbnailURL: thumbnail)
    }

    private func parseTracks(fromJSON json: [String: Any]) -> [Track] {
        var items: [[String: Any]] = []
        findAllDicts(forKey: "musicResponsiveListItemRenderer", in: json, into: &items)
        var seen = Set<String>()
        var tracks: [Track] = []
        for item in items {
            if let track = parseSongItem(item), !seen.contains(track.id) {
                seen.insert(track.id)
                tracks.append(track)
            }
        }
        return tracks
    }

    // MARK: - Search + suggestions

    func search(query: String, completion: @escaping (Result<[Track], NSError>) -> Void) {
        var body = webContext()
        body["query"] = query
        body["params"] = "EgWKAQIIAWoKEAoQAxAEEAUQCg==" // chi loc Bai hat
        postJSON(urlString: "https://music.youtube.com/youtubei/v1/search?key=\(webKey)&prettyPrint=false",
                 body: body, userAgent: webUA, tag: "SEARCH") { [weak self] result in
            guard let self = self else { return }
            switch result {
            case .failure(let error):
                completion(.failure(error))
            case .success(let json):
                let tracks = self.parseTracks(fromJSON: json)
                if !tracks.isEmpty {
                    self.log("SEARCH \"\(query)\" -> \(tracks.count) bài")
                    completion(.success(tracks))
                } else {
                    var plain = self.webContext()
                    plain["query"] = query
                    self.postJSON(urlString: "https://music.youtube.com/youtubei/v1/search?key=\(self.webKey)&prettyPrint=false",
                                  body: plain, userAgent: self.webUA, tag: "SEARCH-RETRY") { second in
                        switch second {
                        case .failure(let error):
                            completion(.failure(error))
                        case .success(let json2):
                            let tracks2 = self.parseTracks(fromJSON: json2)
                            self.log("SEARCH \"\(query)\" (không lọc) -> \(tracks2.count) bài")
                            completion(.success(tracks2))
                        }
                    }
                }
            }
        }
    }

    /// Goi y khi dang go (endpoint goi y cong khai cua Google cho YouTube).
    func suggestions(query: String, completion: @escaping ([String]) -> Void) {
        let encoded = query.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? ""
        let urlString = "https://suggestqueries.google.com/complete/search?client=firefox&ds=yt&hl=vi&q=\(encoded)"
        getJSON(urlString: urlString, userAgent: webUA, tag: "SUGGEST") { result in
            switch result {
            case .failure:
                completion([])
            case .success(let object):
                if let array = object as? [Any], array.count >= 2,
                   let list = array[1] as? [String] {
                    completion(list)
                } else {
                    completion([])
                }
            }
        }
    }

    // MARK: - Explore (Thinh hanh / Nhac moi / Nhac hot)

    enum ExploreKind: String {
        case trending
        case newReleases
        case hot
    }

    func explore(kind: ExploreKind, country: String, completion: @escaping (Result<[Track], NSError>) -> Void) {
        let queries: [ExploreKind: [String: String]] = [
            .trending: [
                "VN": "nhạc trẻ hot thịnh hành 2026",
                "US": "top hits 2026 billboard",
                "KR": "kpop hot hits 2026",
                "JP": "jpop hot hits 2026"
            ],
            .newReleases: [
                "VN": "nhạc mới phát hành tuần này",
                "US": "new music releases this week",
                "KR": "kpop new releases this week",
                "JP": "jpop new releases this week"
            ],
            .hot: [
                "VN": "nhạc hot nhất hiện nay",
                "US": "hot hits right now",
                "KR": "kpop hot hits right now",
                "JP": "jpop hot hits right now"
            ]
        ]
        let query = queries[kind]?[country] ?? queries[kind]?["VN"] ?? "nhạc hot"
        search(query: query, completion: completion)
    }

    func trending(country: String, completion: @escaping (Result<[Track], NSError>) -> Void) {
        explore(kind: .trending, country: country, completion: completion)
    }

    // MARK: - Playlist import

    static func extractPlaylistId(from text: String) -> String? {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.hasPrefix("PL") || trimmed.hasPrefix("OLAK") || trimmed.hasPrefix("RD") {
            return trimmed
        }
        if let range = trimmed.range(of: "list=") {
            let rest = trimmed[range.upperBound...]
            let id = rest.prefix(while: { $0.isLetter || $0.isNumber || $0 == "-" || $0 == "_" })
            if !id.isEmpty { return String(id) }
        }
        return nil
    }

    func fetchPlaylist(id: String, completion: @escaping (Result<(title: String, tracks: [Track]), NSError>) -> Void) {
        var collected: [Track] = []
        var title = "Playlist YouTube"

        func page(continuation: String?, depth: Int) {
            var body = webContext()
            if let continuation = continuation {
                body["continuation"] = continuation
            } else {
                body["browseId"] = "VL" + id
            }
            postJSON(urlString: "https://music.youtube.com/youtubei/v1/browse?key=\(webKey)&prettyPrint=false",
                     body: body, userAgent: webUA, tag: "PLAYLIST") { [weak self] result in
                guard let self = self else { return }
                switch result {
                case .failure(let error):
                    if collected.isEmpty { completion(.failure(error)) }
                    else { completion(.success((title, collected))) }
                case .success(let json):
                    if depth == 0,
                       let headerTitle = self.findDict(forKey: "musicDetailHeaderRenderer", in: json),
                       let runs = self.dig(headerTitle, ["title", "runs"]) as? [[String: Any]],
                       let first = runs.first, let text = first["text"] as? String {
                        title = text
                    }
                    let pageTracks = self.parseTracks(fromJSON: json)
                    for track in pageTracks where !collected.contains(where: { $0.id == track.id }) {
                        collected.append(track)
                    }
                    var nextToken: String?
                    if let shelf = self.findDict(forKey: "musicPlaylistShelfRenderer", in: json),
                       let continuations = shelf["continuations"] as? [[String: Any]],
                       let first = continuations.first {
                        nextToken = self.dig(first, ["nextContinuationData", "continuation"]) as? String
                    }
                    if let token = nextToken, depth < 2 {
                        page(continuation: token, depth: depth + 1)
                    } else {
                        self.log("PLAYLIST \"\(title)\" -> \(collected.count) bài")
                        completion(.success((title, collected)))
                    }
                }
            }
        }
        page(continuation: nil, depth: 0)
    }

    // MARK: - Stream resolution

    private struct ClientSpec {
        var name: String
        var key: String
        var host: String
        var userAgent: String
        var makeContext: (String) -> [String: Any]
    }

    private func playerClients() -> [ClientSpec] {
        [
            // ANDROID ban moi: duong DUY NHAT song tren may that o ban 1.0.1
            // (17/17 lan phat OK) -> dua len dau hang, bam bai la phat ngay.
            ClientSpec(name: "ANDROID", key: androidKey, host: "https://www.youtube.com",
                       userAgent: "com.google.android.youtube/20.10.38 (Linux; U; Android 14) gzip",
                       makeContext: { _ in ["client": [
                           "clientName": "ANDROID",
                           "clientVersion": "20.10.38",
                           "androidSdkVersion": 34,
                           "hl": "en", "gl": "US"
                       ]] }),
            // IOS ban moi
            ClientSpec(name: "IOS", key: iosKey, host: "https://www.youtube.com",
                       userAgent: "com.google.ios.youtube/20.10.4 (iPhone16,2; U; CPU iOS 18_2_1 like Mac OS X;)",
                       makeContext: { _ in ["client": [
                           "clientName": "IOS",
                           "clientVersion": "20.10.4",
                           "deviceMake": "Apple",
                           "deviceModel": "iPhone16,2",
                           "osName": "iPhone",
                           "osVersion": "18.2.1.22C161",
                           "hl": "en", "gl": "US"
                       ]] }),
            // WEB_REMIX (YouTube Music)
            ClientSpec(name: "WEB_REMIX", key: webKey, host: "https://music.youtube.com",
                       userAgent: webUA,
                       makeContext: { _ in ["client": [
                           "clientName": "WEB_REMIX",
                           "clientVersion": "1.20241127.01.00",
                           "hl": "en", "gl": "US"
                       ]] }),
            // ANDROID_VR: ban 1.0.1 bi LOGIN_REQUIRED ("confirm you're not a bot")
            // 17/17 lan -> chi con lam du phong gan cuoi.
            ClientSpec(name: "ANDROID_VR", key: androidKey, host: "https://www.youtube.com",
                       userAgent: "com.google.android.apps.youtube.vr.oculus/1.65.10 (Linux; U; Android 12L; eureka-user Build/SQ3A.220605.009.A1) gzip",
                       makeContext: { _ in ["client": [
                           "clientName": "ANDROID_VR",
                           "clientVersion": "1.65.10",
                           "deviceMake": "Oculus",
                           "deviceModel": "Quest 3",
                           "androidSdkVersion": 32,
                           "osName": "Android",
                           "osVersion": "12L",
                           "hl": "en", "gl": "US"
                       ]] }),
            // TVHTML5 nhung: ban 1.0.1 bao "YouTube is no longer supported in
            // this application or device" 17/17 lan -> du phong cuoi.
            ClientSpec(name: "TV_EMBED", key: mainKey, host: "https://www.youtube.com",
                       userAgent: "Mozilla/5.0 (ChromiumStylePlatform) Cobalt/Version",
                       makeContext: { videoId in [
                           "client": [
                               "clientName": "TVHTML5_SIMPLY_EMBEDDED_PLAYER",
                               "clientVersion": "2.0",
                               "hl": "en", "gl": "US"
                           ],
                           "thirdParty": ["embedUrl": "https://www.youtube.com/embed/\(videoId)"]
                       ] }),
            // WEB nhung: ban 1.0.1 bao "This video is unavailable" 17/17 lan
            // -> du phong cuoi cung phia Innertube.
            ClientSpec(name: "WEB_EMBED", key: mainKey, host: "https://www.youtube.com",
                       userAgent: desktopUA,
                       makeContext: { videoId in [
                           "client": [
                               "clientName": "WEB_EMBEDDED_PLAYER",
                               "clientVersion": "1.20250909.01.00",
                               "hl": "en", "gl": "US"
                           ],
                           "thirdParty": ["embedUrl": "https://www.youtube.com/embed/\(videoId)"]
                       ] })
        ]
    }

    /// Lay link stream truc tiep. Thu lan luot: ANDROID (duong da chung minh
    /// tren may that o 1.0.1) -> IOS -> WEB_REMIX -> ANDROID_VR -> TV nhung
    /// -> WEB nhung -> Piped -> Invidious.
    /// Ban 1.0.5: them tham so forceMuxed va tra them isAdaptive trong ket
    /// qua, phuc vu 2 viec:
    /// - Che do nhac thuan (wantVideo=false, forceMuxed=false): uu tien
    ///   TIENG TACH (adaptive, ep AAC) - file tieng thuan thi phat nen sach,
    ///   khong dinh luat "file co hinh ra nen bi dung" nhu ban gop. Kem theo
    ///   la danh tinh client Android o phia AVPlayer (PlayerManager gan UA
    ///   Android cho asset) de qua cua HTTP 403 (bang chung log may that
    ///   1.0.3: item tieng tach chet voi CoreMediaErrorDomain -12660 /
    ///   HTTP 403 Forbidden trong khi ban gop itag 18 phat duoc).
    /// - wantVideo=true hoac forceMuxed=true: uu tien BAN GOP (muxed).
    ///   forceMuxed la duong lui cua PlayerManager khi item tieng tach chet.
    func streamURL(videoId: String, wantVideo: Bool, forceMuxed: Bool = false,
                   completion: @escaping (Result<(url: URL, isVideo: Bool, source: String, isAdaptive: Bool), NSError>) -> Void) {
        log("STREAM bắt đầu: video=\(videoId) wantVideo=\(wantVideo) forceMuxed=\(forceMuxed)")
        let clients = playerClients()

        func failAll(_ summary: String) {
            log("STREAM THẤT BẠI mọi đường: \(summary)")
            completion(.failure(NSError(domain: "Innertube", code: -3, userInfo: [
                NSLocalizedDescriptionKey: "Không lấy được link phát ở mọi đường. Gửi file log ở tab Thêm > Nhật ký cho em xem nhé."
            ])))
        }

        func attemptInvidious(index: Int, priorSummary: String) {
            let instances = [
                "https://inv.nadeko.net",
                "https://invidious.nerdvpn.de",
                "https://yt.chocolatemoo53.com"
            ]
            if index >= instances.count {
                failAll(priorSummary)
                return
            }
            let base = instances[index]
            getJSON(urlString: "\(base)/api/v1/videos/\(videoId)", userAgent: desktopUA,
                    tag: "STREAM invidious[\(index)]") { [weak self] result in
                guard let self = self else { return }
                switch result {
                case .failure:
                    attemptInvidious(index: index + 1, priorSummary: priorSummary)
                case .success(let object):
                    guard let json = object as? [String: Any] else {
                        attemptInvidious(index: index + 1, priorSummary: priorSummary)
                        return
                    }
                    if wantVideo {
                        let formatStreams = json["formatStreams"] as? [[String: Any]] ?? []
                        let direct = formatStreams.filter { ($0["url"] as? String) != nil }
                        if let best = direct.last, let urlString = best["url"] as? String, let url = URL(string: urlString) {
                            self.log("STREAM OK qua Invidious \(base) (có hình)")
                            completion(.success((url, true, "Invidious", false)))
                            return
                        }
                    }
                    let adaptive = json["adaptiveFormats"] as? [[String: Any]] ?? []
                    let audios = adaptive.filter {
                        (($0["type"] as? String) ?? "").hasPrefix("audio") && ($0["url"] as? String) != nil
                    }
                    // Cung ep AAC (type chua "mp4a") nhu duong Innertube.
                    let aacAudios = audios.filter { (($0["type"] as? String) ?? "").contains("mp4a") }
                    let audioPool = aacAudios.isEmpty ? audios : aacAudios
                    let best = audioPool.max(by: {
                        (Int(($0["bitrate"] as? String) ?? "0") ?? 0) < (Int(($1["bitrate"] as? String) ?? "0") ?? 0)
                    })
                    if let format = best, let urlString = format["url"] as? String, let url = URL(string: urlString) {
                        self.log("STREAM OK qua Invidious \(base) (chỉ tiếng, type=\(format["type"] as? String ?? "?"))")
                        completion(.success((url, false, "Invidious", true)))
                    } else {
                        self.log("STREAM invidious \(base): không có định dạng audio có link (adaptive=\(adaptive.count))")
                        attemptInvidious(index: index + 1, priorSummary: priorSummary)
                    }
                }
            }
        }

        func attemptPiped(index: Int) {
            let instances = [
                "https://pipedapi.adminforge.de",
                "https://pipedapi.reallyaweso.me",
                "https://pipedapi.leptons.xyz",
                "https://pipedapi.kavin.rocks"
            ]
            if index >= instances.count {
                attemptInvidious(index: 0, priorSummary: "Innertube + Piped đều trượt")
                return
            }
            let base = instances[index]
            getJSON(urlString: "\(base)/streams/\(videoId)", userAgent: desktopUA,
                    tag: "STREAM piped[\(index)]") { [weak self] result in
                guard let self = self else { return }
                switch result {
                case .failure:
                    attemptPiped(index: index + 1)
                case .success(let object):
                    guard let json = object as? [String: Any] else {
                        attemptPiped(index: index + 1)
                        return
                    }
                    if wantVideo {
                        let formatStreams = json["formatStreams"] as? [[String: Any]] ?? []
                        let direct = formatStreams.filter { ($0["url"] as? String) != nil }
                        if let best = direct.last, let urlString = best["url"] as? String, let url = URL(string: urlString) {
                            self.log("STREAM OK qua Piped \(base) (có hình)")
                            completion(.success((url, true, "Piped", false)))
                            return
                        }
                    }
                    let audioStreams = json["audioStreams"] as? [[String: Any]] ?? []
                    let direct = audioStreams.filter { ($0["url"] as? String) != nil }
                    // Cung ep AAC (codec "mp4a..." / mimeType audio/mp4) nhu Innertube.
                    let aacStreams = direct.filter {
                        (($0["codec"] as? String) ?? "").contains("mp4a")
                            || (($0["mimeType"] as? String) ?? "").contains("audio/mp4")
                    }
                    let audioPool = aacStreams.isEmpty ? direct : aacStreams
                    let best = audioPool.max(by: { (($0["bitrate"] as? Int) ?? 0) < (($1["bitrate"] as? Int) ?? 0) })
                    if let format = best, let urlString = format["url"] as? String, let url = URL(string: urlString) {
                        self.log("STREAM OK qua Piped \(base) (chỉ tiếng, codec=\(format["codec"] as? String ?? "?"))")
                        completion(.success((url, false, "Piped", true)))
                    } else {
                        self.log("STREAM piped \(base): không có audio stream có link (audioStreams=\(audioStreams.count))")
                        attemptPiped(index: index + 1)
                    }
                }
            }
        }

        func attemptClient(index: Int) {
            if index >= clients.count {
                attemptPiped(index: 0)
                return
            }
            let client = clients[index]
            let body: [String: Any] = [
                "context": client.makeContext(videoId),
                "videoId": videoId,
                "contentCheckOk": true,
                "racyCheckOk": true,
                "playbackContext": ["contentPlaybackContext": ["vis": 0, "splay": false]]
            ]
            postJSON(urlString: "\(client.host)/youtubei/v1/player?key=\(client.key)&prettyPrint=false",
                     body: body, userAgent: client.userAgent, tag: "STREAM \(client.name)") { [weak self] result in
                guard let self = self else { return }
                switch result {
                case .failure:
                    attemptClient(index: index + 1)
                case .success(let json):
                    let picked = self.pickStream(fromJSON: json, wantVideo: wantVideo, forceMuxed: forceMuxed, clientName: client.name)
                    if let picked = picked {
                        self.log("STREAM OK qua \(client.name) (isVideo=\(picked.1), \(picked.2))")
                        completion(.success((picked.0, picked.1, client.name, picked.3)))
                    } else {
                        attemptClient(index: index + 1)
                    }
                }
            }
        }
        attemptClient(index: 0)
    }

    /// Doc playabilityStatus + streamingData, ghi log day du, tra link neu co.
    /// Ban 1.0.5: thu tu uu tien phu thuoc che do (ly do xem o streamURL):
    /// - wantVideo=true hoac forceMuxed=true: BAN GOP truoc (itag 22 -> 18
    ///   -> dau tien), khong co moi roi xuong tieng tach.
    /// - Nhac thuan (wantVideo=false, forceMuxed=false): TIENG TACH truoc
    ///   (ep AAC), khong co moi roi xuong ban gop. Tieng tach la file tieng
    ///   thuan -> phat nen khong bi he thong dung nhu file co ranh hinh;
    ///   rui ro 403 cua no da co danh tinh Android o phia AVPlayer + duong
    ///   lui tu dong ve ban gop trong PlayerManager bao ke.
    private func pickStream(fromJSON json: [String: Any], wantVideo: Bool, forceMuxed: Bool, clientName: String) -> (url: URL, isVideo: Bool, detail: String, isAdaptive: Bool)? {
        let playability = json["playabilityStatus"] as? [String: Any]
        let status = playability?["status"] as? String ?? "?"
        let reason = playability?["reason"] as? String ?? ""
        guard let streaming = json["streamingData"] as? [String: Any] else {
            log("STREAM \(clientName): status=\(status) reason=\"\(reason)\" KHÔNG có streamingData")
            return nil
        }
        let formats = streaming["formats"] as? [[String: Any]] ?? []
        let adaptive = streaming["adaptiveFormats"] as? [[String: Any]] ?? []
        let audios = adaptive.filter { (($0["mimeType"] as? String) ?? "").hasPrefix("audio") }
        let audiosWithURL = audios.filter { ($0["url"] as? String) != nil }
        let formatsWithURL = formats.filter { ($0["url"] as? String) != nil }
        log("STREAM \(clientName): status=\(status) reason=\"\(reason)\" formats=\(formats.count)(url \(formatsWithURL.count)) audio=\(audios.count)(url \(audiosWithURL.count))")

        func muxedPick() -> (url: URL, isVideo: Bool, detail: String, isAdaptive: Bool)? {
            let preferred = formatsWithURL.first(where: { ($0["itag"] as? Int) == 22 })
                ?? formatsWithURL.first(where: { ($0["itag"] as? Int) == 18 })
                ?? formatsWithURL.first
            guard let format = preferred, let urlString = format["url"] as? String,
                  let url = URL(string: urlString) else { return nil }
            let mime = format["mimeType"] as? String ?? "?"
            let itag = format["itag"] as? Int ?? -1
            return (url, wantVideo, "loại=gộp itag=\(itag) mime=\(mime)", false)
        }

        func adaptivePick() -> (url: URL, isVideo: Bool, detail: String, isAdaptive: Bool)? {
            // Uu tien AAC (mp4a): AVPlayer cua iOS khong giai ma duoc Opus.
            let aacAudios = audiosWithURL.filter { (($0["mimeType"] as? String) ?? "").contains("mp4a") }
            let audioPool = aacAudios.isEmpty ? audiosWithURL : aacAudios
            let best = audioPool.max(by: { (($0["bitrate"] as? Int) ?? 0) < (($1["bitrate"] as? Int) ?? 0) })
            guard let format = best, let urlString = format["url"] as? String,
                  let url = URL(string: urlString) else { return nil }
            let mime = format["mimeType"] as? String ?? "?"
            let itag = format["itag"] as? Int ?? -1
            return (url, false, "loại=tiếng-tách itag=\(itag) mime=\(mime)", true)
        }

        if wantVideo || forceMuxed {
            return muxedPick() ?? adaptivePick()
        }
        return adaptivePick() ?? muxedPick()
    }
}
