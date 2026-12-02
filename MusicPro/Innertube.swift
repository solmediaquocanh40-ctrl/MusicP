import Foundation

/// Client Innertube (API noi bo cua YouTube / YouTube Music) - khong can
/// dang nhap, khong can API key ca nhan. Dung cho: tim kiem, lay danh sach
/// thinh hanh (qua cau tim kiem theo quoc gia), nhap playlist, va lay link
/// stream de phat. Luu y: YouTube doi API la phai cap nhat lai client nay.
final class Innertube {
    static let shared = Innertube()

    private let webKey = "AIzaSyC9XL3ZjWddXya6X74dJoCTL-WEYFDNX30"   // WEB_REMIX (YouTube Music web)
    private let androidKey = "AIzaSyA8eiZmM1FaDVjRy-df2KTyQ_vz_yYM39w" // ANDROID (YouTube app)
    private let iosKey = "AIzaSyB-63vPrdThhKuerbB2N_l7Kwwcxj6yUAc"     // IOS (YouTube app)

    private let session: URLSession = {
        let config = URLSessionConfiguration.default
        config.timeoutIntervalForRequest = 25
        return URLSession(configuration: config)
    }()

    // MARK: - HTTP helpers

    private func postJSON(urlString: String, body: [String: Any], userAgent: String,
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
        request.setValue("https://music.youtube.com", forHTTPHeaderField: "Origin")
        request.httpBody = try? JSONSerialization.data(withJSONObject: body, options: [])
        session.dataTask(with: request) { data, response, error in
            if let error = error {
                completion(.failure(error as NSError))
                return
            }
            guard let data = data,
                  let object = try? JSONSerialization.jsonObject(with: data, options: []),
                  let dict = object as? [String: Any] else {
                completion(.failure(NSError(domain: "Innertube", code: -2,
                                            userInfo: [NSLocalizedDescriptionKey: "Phản hồi không đọc được"])))
                return
            }
            completion(.success(dict))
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

    private let webUA = "Mozilla/5.0 (iPhone; CPU iPhone OS 16_3 like Mac OS X) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/16.3 Mobile/15E148 Safari/604.1"

    // MARK: - JSON digging helpers

    private func dig(_ dict: [String: Any]?, _ path: [String]) -> Any? {
        var current: Any? = dict
        for key in path {
            current = (current as? [String: Any])?[key]
            if current == nil { return nil }
        }
        return current
    }

    /// Tim dict con dau tien (theo chieu sau) chua khoa cho truoc.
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

    /// Tim moi dict co khoa cho truoc (dung de gom cac muc bai hat).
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

    /// Parse 1 muc musicResponsiveListItemRenderer thanh Track.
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

    // MARK: - Search

    func search(query: String, completion: @escaping (Result<[Track], NSError>) -> Void) {
        // params = chi loc Bai hat (Songs) cua YouTube Music
        var body = webContext()
        body["query"] = query
        body["params"] = "EgWKAQIIAWoKEAoQAxAEEAUQCg=="
        postJSON(urlString: "https://music.youtube.com/youtubei/v1/search?key=\(webKey)&prettyPrint=false",
                 body: body, userAgent: webUA) { [weak self] result in
            guard let self = self else { return }
            switch result {
            case .failure(let error):
                completion(.failure(error))
            case .success(let json):
                let tracks = self.parseTracks(fromJSON: json)
                if !tracks.isEmpty {
                    completion(.success(tracks))
                } else {
                    // Thu lai khong loc (doi khi params loc lam rong ket qua)
                    var plain = self.webContext()
                    plain["query"] = query
                    self.postJSON(urlString: "https://music.youtube.com/youtubei/v1/search?key=\(self.webKey)&prettyPrint=false",
                                  body: plain, userAgent: self.webUA) { second in
                        switch second {
                        case .failure(let error): completion(.failure(error))
                        case .success(let json2): completion(.success(self.parseTracks(fromJSON: json2)))
                        }
                    }
                }
            }
        }
    }

    /// Danh sach thinh hanh theo quoc gia: dung cau tim kiem dac trung cua tung nuoc.
    func trending(country: String, completion: @escaping (Result<[Track], NSError>) -> Void) {
        let queries: [String: String] = [
            "VN": "nhạc trẻ hot thịnh hành 2026",
            "US": "top hits 2026 billboard",
            "KR": "kpop hot hits 2026",
            "JP": "jpop hot hits 2026"
        ]
        search(query: queries[country] ?? queries["VN"]!, completion: completion)
    }

    // MARK: - Playlist import

    /// Trich playlistId tu link YouTube / YouTube Music.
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
                     body: body, userAgent: webUA) { [weak self] result in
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
                    // Trang tiep theo (toi da 3 trang ~ 300 bai)
                    var nextToken: String?
                    if let shelf = self.findDict(forKey: "musicPlaylistShelfRenderer", in: json),
                       let continuations = shelf["continuations"] as? [[String: Any]],
                       let first = continuations.first {
                        nextToken = self.dig(first, ["nextContinuationData", "continuation"]) as? String
                    }
                    if let token = nextToken, depth < 2 {
                        page(continuation: token, depth: depth + 1)
                    } else {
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
        var userAgent: String
        var context: [String: Any]
    }

    private func playerClients() -> [ClientSpec] {
        [
            ClientSpec(
                name: "ANDROID",
                key: androidKey,
                userAgent: "com.google.android.youtube/19.09.37 (Linux; U; Android 11) gzip",
                context: ["client": [
                    "clientName": "ANDROID",
                    "clientVersion": "19.09.37",
                    "androidSdkVersion": 30,
                    "hl": "en",
                    "gl": "US"
                ]]
            ),
            ClientSpec(
                name: "IOS",
                key: iosKey,
                userAgent: "com.google.ios.youtube/19.09.3 (iPhone16,2; U; CPU iOS 17_4 like Mac OS X;)",
                context: ["client": [
                    "clientName": "IOS",
                    "clientVersion": "19.09.3",
                    "deviceModel": "iPhone16,2",
                    "hl": "en",
                    "gl": "US"
                ]]
            ),
            ClientSpec(
                name: "WEB",
                key: webKey,
                userAgent: webUA,
                context: ["client": [
                    "clientName": "WEB",
                    "clientVersion": "2.20241127.01.00",
                    "hl": "en",
                    "gl": "US"
                ]]
            )
        ]
    }

    /// Lay link stream truc tiep. wantVideo = true -> ban co hinh (itag 22/18),
    /// false -> chi am thanh (bitrate cao nhat). Thu lan luot 3 client.
    func streamURL(videoId: String, wantVideo: Bool,
                   completion: @escaping (Result<(url: URL, isVideo: Bool), NSError>) -> Void) {
        let clients = playerClients()

        func attempt(index: Int) {
            if index >= clients.count {
                completion(.failure(NSError(domain: "Innertube", code: -3, userInfo: [
                    NSLocalizedDescriptionKey: "Không lấy được link phát (video có thể bị giới hạn tuổi/khu vực)"
                ])))
                return
            }
            let client = clients[index]
            let body: [String: Any] = [
                "context": client.context,
                "videoId": videoId,
                "contentCheckOk": true,
                "racyCheckOk": true,
                "playbackContext": ["contentPlaybackContext": ["vis": 0, "splay": false]]
            ]
            postJSON(urlString: "https://www.youtube.com/youtubei/v1/player?key=\(client.key)&prettyPrint=false",
                     body: body, userAgent: client.userAgent) { [weak self] result in
                guard let self = self else { return }
                switch result {
                case .failure:
                    attempt(index: index + 1)
                case .success(let json):
                    if let picked = self.pickStream(fromJSON: json, wantVideo: wantVideo) {
                        completion(.success(picked))
                    } else {
                        attempt(index: index + 1)
                    }
                }
            }
        }
        attempt(index: 0)
    }

    private func pickStream(fromJSON json: [String: Any], wantVideo: Bool) -> (url: URL, isVideo: Bool)? {
        guard let streaming = json["streamingData"] as? [String: Any] else { return nil }

        if wantVideo {
            let formats = streaming["formats"] as? [[String: Any]] ?? []
            let direct = formats.filter { ($0["url"] as? String) != nil }
            let preferred = direct.first(where: { ($0["itag"] as? Int) == 22 })
                ?? direct.first(where: { ($0["itag"] as? Int) == 18 })
                ?? direct.first
            if let format = preferred, let urlString = format["url"] as? String, let url = URL(string: urlString) {
                return (url, true)
            }
        }

        let adaptive = streaming["adaptiveFormats"] as? [[String: Any]] ?? []
        let audios = adaptive.filter {
            (($0["mimeType"] as? String) ?? "").hasPrefix("audio") && ($0["url"] as? String) != nil
        }
        let best = audios.max(by: { (($0["bitrate"] as? Int) ?? 0) < (($1["bitrate"] as? Int) ?? 0) })
        if let format = best, let urlString = format["url"] as? String, let url = URL(string: urlString) {
            return (url, false)
        }
        return nil
    }
}
