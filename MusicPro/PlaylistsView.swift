import SwiftUI

/// Tab 1 - Playlist: nghe gan day, yeu thich, playlist tu tao.
struct PlaylistsView: View {
    @EnvironmentObject var player: PlayerManager
    @EnvironmentObject var library: LibraryStore
    @State private var showCreate = false
    @State private var pickerTrack: Track?

    var body: some View {
        NavigationView {
            List {
                Section(header: Text("Nghe gần đây")) {
                    if library.recents.isEmpty {
                        Text("Chưa nghe bài nào. Sang tab Tìm kiếm chọn 1 bài nhé.")
                            .foregroundColor(Color.gray)
                            .font(.system(size: 13.5))
                    } else {
                        ForEach(library.recents) { track in
                            Button(action: { player.play(track: track, in: library.recents) }) {
                                TrackRow(track: track,
                                         isCurrent: player.currentTrack?.id == track.id,
                                         onMore: { pickerTrack = track })
                            }
                            .buttonStyle(PlainButtonStyle())
                        }
                    }
                }

                Section(header: Text("Playlist của tôi")) {
                    NavigationLink(destination: TrackListScreen(
                        title: "Yêu thích",
                        tracks: library.favorites,
                        onRemove: { library.toggleFavorite($0) }
                    )) {
                        HStack(spacing: 12) {
                            ZStack {
                                RoundedRectangle(cornerRadius: 8)
                                    .fill(LinearGradient(gradient: Gradient(colors: [
                                        Color(red: 0.925, green: 0.282, blue: 0.600),
                                        Color(red: 0.486, green: 0.227, blue: 0.929)
                                    ]), startPoint: .topLeading, endPoint: .bottomTrailing))
                                Image(systemName: "heart.fill")
                                    .foregroundColor(Color.white)
                            }
                            .frame(width: 52, height: 52)
                            VStack(alignment: .leading, spacing: 3) {
                                Text("Yêu thích")
                                    .font(.system(size: 15, weight: .semibold))
                                Text("\(library.favorites.count) bài")
                                    .font(.system(size: 12.5))
                                    .foregroundColor(Color.gray)
                            }
                        }
                    }

                    ForEach(library.playlists) { playlist in
                        NavigationLink(destination: PlaylistDetailView(playlistId: playlist.id)) {
                            HStack(spacing: 12) {
                                ZStack {
                                    RoundedRectangle(cornerRadius: 8)
                                        .fill(LinearGradient(gradient: Gradient(colors: [
                                            Color(red: 0.486, green: 0.227, blue: 0.929),
                                            Color(red: 0.180, green: 0.063, blue: 0.396)
                                        ]), startPoint: .topLeading, endPoint: .bottomTrailing))
                                    Image(systemName: "music.note.list")
                                        .foregroundColor(Color.white)
                                }
                                .frame(width: 52, height: 52)
                                VStack(alignment: .leading, spacing: 3) {
                                    Text(playlist.name)
                                        .font(.system(size: 15, weight: .semibold))
                                        .lineLimit(1)
                                    Text("\(playlist.tracks.count) bài")
                                        .font(.system(size: 12.5))
                                        .foregroundColor(Color.gray)
                                }
                            }
                        }
                    }
                    .onDelete { offsets in
                        for index in offsets {
                            library.deletePlaylist(id: library.playlists[index].id)
                        }
                    }

                    Button(action: { showCreate = true }) {
                        HStack {
                            Image(systemName: "plus.circle.fill")
                            Text("Tạo playlist mới")
                        }
                        .foregroundColor(Color(red: 0.486, green: 0.227, blue: 0.929))
                    }
                }

                if player.currentTrack != nil {
                    Section {
                        Color.clear
                            .frame(height: 58)
                            .listRowInsets(EdgeInsets())
                    }
                }
            }
            .listStyle(GroupedListStyle())
            .navigationBarTitle("Danh sách phát")
            .navigationBarItems(trailing: Button(action: { showCreate = true }) {
                Image(systemName: "plus")
            })
        }
        .navigationViewStyle(StackNavigationViewStyle())
        .sheet(isPresented: $showCreate) {
            CreatePlaylistView().environmentObject(library)
        }
        .sheet(item: $pickerTrack) { track in
            PlaylistPickerView(track: track).environmentObject(library)
        }
    }
}

/// Man danh sach bai dung chung (yeu thich / chi tiet playlist).
struct TrackListScreen: View {
    let title: String
    let tracks: [Track]
    var onRemove: ((Track) -> Void)? = nil
    @EnvironmentObject var player: PlayerManager
    @EnvironmentObject var library: LibraryStore
    @State private var pickerTrack: Track?

    var body: some View {
        List {
            if tracks.isEmpty {
                Text("Chưa có bài nào trong danh sách này.")
                    .foregroundColor(Color.gray)
                    .font(.system(size: 13.5))
            } else {
                if tracks.count > 1 {
                    Button(action: {
                        if let first = tracks.first {
                            player.play(track: first, in: tracks)
                        }
                    }) {
                        HStack {
                            Image(systemName: "play.circle.fill")
                                .font(.system(size: 20))
                            Text("Phát tất cả (\(tracks.count) bài)")
                                .font(.system(size: 15, weight: .semibold))
                        }
                        .foregroundColor(Color(red: 0.486, green: 0.227, blue: 0.929))
                    }
                }
                ForEach(tracks) { track in
                    Button(action: { player.play(track: track, in: tracks) }) {
                        TrackRow(track: track,
                                 isCurrent: player.currentTrack?.id == track.id,
                                 onMore: { pickerTrack = track })
                    }
                    .buttonStyle(PlainButtonStyle())
                }
                .onDelete { offsets in
                    guard let onRemove = onRemove else { return }
                    for index in offsets { onRemove(tracks[index]) }
                }
            }
            if player.currentTrack != nil {
                Section {
                    Color.clear
                        .frame(height: 58)
                        .listRowInsets(EdgeInsets())
                }
            }
        }
        .listStyle(GroupedListStyle())
        .navigationBarTitle(title, displayMode: .inline)
        .sheet(item: $pickerTrack) { track in
            PlaylistPickerView(track: track).environmentObject(library)
        }
    }
}

/// Chi tiet 1 playlist tu tao (doc du lieu song tu LibraryStore).
struct PlaylistDetailView: View {
    let playlistId: String
    @EnvironmentObject var library: LibraryStore

    var body: some View {
        if let playlist = library.playlist(id: playlistId) {
            TrackListScreen(title: playlist.name,
                            tracks: playlist.tracks,
                            onRemove: { library.remove($0, fromPlaylist: playlistId) })
        } else {
            Text("Playlist đã bị xoá")
                .foregroundColor(Color.gray)
        }
    }
}
