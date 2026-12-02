import Foundation

/// Thu vien ca nhan: playlist tu tao, bai yeu thich, bai nghe gan day.
/// Luu JSON trong Documents/library.json.
final class LibraryStore: ObservableObject {
    @Published var playlists: [Playlist] = []
    @Published var favorites: [Track] = []
    @Published var recents: [Track] = []

    private struct Persist: Codable {
        var playlists: [Playlist]
        var favorites: [Track]
        var recents: [Track]
    }

    private let fileURL: URL = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
        .appendingPathComponent("library.json")

    init() { load() }

    // MARK: - Persistence

    private func load() {
        guard let data = try? Data(contentsOf: fileURL),
              let decoded = try? JSONDecoder().decode(Persist.self, from: data) else { return }
        playlists = decoded.playlists
        favorites = decoded.favorites
        recents = decoded.recents
    }

    private func save() {
        let snapshot = Persist(playlists: playlists, favorites: favorites, recents: recents)
        if let data = try? JSONEncoder().encode(snapshot) {
            try? data.write(to: fileURL, options: [.atomic])
        }
    }

    // MARK: - Recents

    func addRecent(_ track: Track) {
        recents.removeAll(where: { $0.id == track.id })
        recents.insert(track, at: 0)
        if recents.count > 30 { recents = Array(recents.prefix(30)) }
        save()
    }

    func clearRecents() {
        recents = []
        save()
    }

    // MARK: - Favorites

    func isFavorite(_ track: Track) -> Bool {
        favorites.contains(where: { $0.id == track.id })
    }

    func toggleFavorite(_ track: Track) {
        if isFavorite(track) {
            favorites.removeAll(where: { $0.id == track.id })
        } else {
            favorites.insert(track, at: 0)
        }
        save()
    }

    // MARK: - Playlists

    @discardableResult
    func createPlaylist(name: String, tracks: [Track] = []) -> Playlist {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        let playlist = Playlist(name: trimmed.isEmpty ? "Playlist mới" : trimmed, tracks: tracks)
        playlists.append(playlist)
        save()
        return playlist
    }

    func deletePlaylist(id: String) {
        playlists.removeAll(where: { $0.id == id })
        save()
    }

    func playlist(id: String) -> Playlist? {
        playlists.first(where: { $0.id == id })
    }

    func add(_ track: Track, toPlaylist id: String) {
        guard let idx = playlists.firstIndex(where: { $0.id == id }) else { return }
        if !playlists[idx].tracks.contains(where: { $0.id == track.id }) {
            playlists[idx].tracks.append(track)
            save()
        }
    }

    func remove(_ track: Track, fromPlaylist id: String) {
        guard let idx = playlists.firstIndex(where: { $0.id == id }) else { return }
        playlists[idx].tracks.removeAll(where: { $0.id == track.id })
        save()
    }
}
