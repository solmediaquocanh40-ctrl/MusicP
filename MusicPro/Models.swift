import Foundation

/// Mot bai hat lay tu YouTube (qua Innertube).
struct Track: Codable, Identifiable, Equatable {
    var id: String // videoId
    var title: String
    var artist: String
    var duration: Int // giay, 0 = chua biet
    var thumbnailURL: String

    var durationText: String {
        if duration <= 0 { return "" }
        if duration >= 3600 {
            return String(format: "%d:%02d:%02d", duration / 3600, (duration % 3600) / 60, duration % 60)
        }
        return String(format: "%d:%02d", duration / 60, duration % 60)
    }
}

struct Playlist: Codable, Identifiable, Equatable {
    var id: String
    var name: String
    var tracks: [Track]

    init(id: String = UUID().uuidString, name: String, tracks: [Track] = []) {
        self.id = id
        self.name = name
        self.tracks = tracks
    }
}

enum RepeatMode: Int, Codable {
    case off = 0
    case all = 1
    case one = 2

    mutating func cycle() {
        self = RepeatMode(rawValue: (rawValue + 1) % 3) ?? .off
    }

    var label: String {
        switch self {
        case .off: return "Lặp lại: tắt"
        case .all: return "Lặp lại: tất cả"
        case .one: return "Lặp lại: 1 bài"
        }
    }
}
