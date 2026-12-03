import SwiftUI
import UIKit

/// Tai anh tu URL (thay AsyncImage vi app chay tu iOS 14).
struct RemoteImage: View {
    let urlString: String
    @State private var image: UIImage?

    var body: some View {
        ZStack {
            Color(red: 0.855, green: 0.820, blue: 0.965)
            if let loaded = image {
                Image(uiImage: loaded)
                    .resizable()
                    .scaledToFill()
            } else {
                Image(systemName: "music.note")
                    .foregroundColor(Color(red: 0.486, green: 0.227, blue: 0.929))
            }
        }
        .clipped()
        .onAppear { load() }
    }

    private func load() {
        guard image == nil, let url = URL(string: urlString) else { return }
        URLSession.shared.dataTask(with: url) { data, _, _ in
            if let data = data, let downloaded = UIImage(data: data) {
                DispatchQueue.main.async { self.image = downloaded }
            }
        }.resume()
    }
}

/// 1 dong bai hat trong danh sach.
struct TrackRow: View {
    let track: Track
    var isCurrent: Bool = false
    var rank: Int? = nil
    var onMore: (() -> Void)? = nil

    var body: some View {
        HStack(spacing: 12) {
            if let rank = rank {
                Text("\(rank)")
                    .font(.system(size: 15, weight: .bold))
                    .foregroundColor(rank <= 3
                        ? Color(red: 0.486, green: 0.227, blue: 0.929)
                        : Color.gray)
                    .frame(width: 22)
            }
            RemoteImage(urlString: track.thumbnailURL)
                .frame(width: 52, height: 52)
                .cornerRadius(8)
            VStack(alignment: .leading, spacing: 3) {
                Text(track.title)
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundColor(isCurrent ? Color(red: 0.486, green: 0.227, blue: 0.929) : Color.primary)
                    .lineLimit(1)
                Text(detailText)
                    .font(.system(size: 12.5))
                    .foregroundColor(Color.gray)
                    .lineLimit(1)
            }
            Spacer()
            if isCurrent {
                Image(systemName: "speaker.wave.2.fill")
                    .foregroundColor(Color(red: 0.486, green: 0.227, blue: 0.929))
            }
            if let onMore = onMore {
                Button(action: onMore) {
                    Image(systemName: "ellipsis")
                        .foregroundColor(Color.gray)
                        .frame(width: 30, height: 30)
                }
                .buttonStyle(PlainButtonStyle())
            }
        }
        .contentShape(Rectangle())
    }

    private var detailText: String {
        if track.artist.isEmpty { return track.durationText }
        if track.durationText.isEmpty { return track.artist }
        return "\(track.artist) • \(track.durationText)"
    }
}

/// Thanh phat nho o duoi man hinh.
struct MiniPlayerView: View {
    @EnvironmentObject var player: PlayerManager
    @EnvironmentObject var settings: SettingsStore
    var onOpen: () -> Void

    var body: some View {
        VStack(spacing: 0) {
            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    Color.white.opacity(0.25)
                    Color.white
                        .frame(width: geo.size.width * progressFraction)
                }
            }
            .frame(height: 2.5)
            HStack(spacing: 10) {
                if let track = player.currentTrack {
                    RemoteImage(urlString: track.thumbnailURL)
                        .frame(width: 42, height: 42)
                        .cornerRadius(7)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(track.title)
                            .font(.system(size: 13.5, weight: .semibold))
                            .foregroundColor(Color.white)
                            .lineLimit(1)
                        Text(track.artist)
                            .font(.system(size: 11.5))
                            .foregroundColor(Color.white.opacity(0.75))
                            .lineLimit(1)
                    }
                    Spacer()
                    Button(action: { player.previous() }) {
                        Image(systemName: "backward.end.fill")
                            .foregroundColor(Color.white)
                            .frame(width: 34, height: 34)
                    }
                    .buttonStyle(PlainButtonStyle())
                    Button(action: { player.togglePlayPause() }) {
                        Image(systemName: player.isLoading ? "hourglass" : (player.isPlaying ? "pause.fill" : "play.fill"))
                            .font(.system(size: 20))
                            .foregroundColor(Color.white)
                            .frame(width: 38, height: 38)
                    }
                    .buttonStyle(PlainButtonStyle())
                    Button(action: { player.next(manual: true) }) {
                        Image(systemName: "forward.end.fill")
                            .foregroundColor(Color.white)
                            .frame(width: 34, height: 34)
                    }
                    .buttonStyle(PlainButtonStyle())
                    Button(action: { player.stopAndClear() }) {
                        Image(systemName: "xmark")
                            .font(.system(size: 13, weight: .bold))
                            .foregroundColor(Color.white.opacity(0.85))
                            .frame(width: 30, height: 34)
                    }
                    .buttonStyle(PlainButtonStyle())
                }
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 7)
        }
        .background(settings.theme.gradient)
        .cornerRadius(14)
        .shadow(color: Color.black.opacity(0.25), radius: 10, x: 0, y: 4)
        .padding(.horizontal, 10)
        .onTapGesture { onOpen() }
        .simultaneousGesture(
            DragGesture(minimumDistance: 18)
                .onEnded { value in
                    // Vuot xuong: an thanh phat (nhac van phat, cham nut not nhac de hien lai)
                    if value.translation.height > 32 && abs(value.translation.width) < 60 {
                        player.miniPlayerHidden = true
                    }
                    // Vuot len: mo trinh phat to
                    if value.translation.height < -32 && abs(value.translation.width) < 60 {
                        onOpen()
                    }
                }
        )
    }

    private var progressFraction: CGFloat {
        guard player.duration > 0 else { return 0 }
        return CGFloat(min(1, max(0, player.currentTime / player.duration)))
    }
}

/// Sheet chon playlist de them bai.
struct PlaylistPickerView: View {
    let track: Track
    @EnvironmentObject var library: LibraryStore
    @Environment(\.presentationMode) var presentationMode
    @State private var newName: String = ""

    var body: some View {
        NavigationView {
            List {
                Section(header: Text("Thêm vào playlist")) {
                    ForEach(library.playlists) { playlist in
                        Button(action: {
                            library.add(track, toPlaylist: playlist.id)
                            presentationMode.wrappedValue.dismiss()
                        }) {
                            HStack {
                                Text(playlist.name)
                                    .foregroundColor(Color.primary)
                                Spacer()
                                Text("\(playlist.tracks.count) bài")
                                    .foregroundColor(Color.gray)
                            }
                        }
                    }
                    if library.playlists.isEmpty {
                        Text("Chưa có playlist nào, tạo mới ở dưới nhé")
                            .foregroundColor(Color.gray)
                    }
                }
                Section(header: Text("Tạo playlist mới")) {
                    HStack {
                        TextField("Tên playlist", text: $newName)
                        Button("Tạo") {
                            let created = library.createPlaylist(name: newName)
                            library.add(track, toPlaylist: created.id)
                            presentationMode.wrappedValue.dismiss()
                        }
                        .disabled(newName.trimmingCharacters(in: .whitespaces).isEmpty)
                    }
                }
            }
            .listStyle(GroupedListStyle())
            .navigationBarTitle("Thêm \"\(track.title)\"", displayMode: .inline)
            .navigationBarItems(trailing: Button("Đóng") {
                presentationMode.wrappedValue.dismiss()
            })
        }
    }
}

/// Sheet tao playlist moi (tab Playlist).
struct CreatePlaylistView: View {
    @EnvironmentObject var library: LibraryStore
    @Environment(\.presentationMode) var presentationMode
    @State private var name: String = ""

    var body: some View {
        NavigationView {
            Form {
                TextField("Tên playlist", text: $name)
                Button("Tạo playlist") {
                    library.createPlaylist(name: name)
                    presentationMode.wrappedValue.dismiss()
                }
                .disabled(name.trimmingCharacters(in: .whitespaces).isEmpty)
            }
            .navigationBarTitle("Playlist mới", displayMode: .inline)
            .navigationBarItems(trailing: Button("Huỷ") {
                presentationMode.wrappedValue.dismiss()
            })
        }
    }
}

/// Boc UIActivityViewController cho nut chia se.
struct ShareSheet: UIViewControllerRepresentable {
    let items: [Any]

    func makeUIViewController(context: Context) -> UIActivityViewController {
        UIActivityViewController(activityItems: items, applicationActivities: nil)
    }

    func updateUIViewController(_ uiViewController: UIActivityViewController, context: Context) {}
}

/// Man xem log loi (tab Them > Nhat ky): doc MusicPro.log, co nut gui file.
struct LogView: View {
    @Environment(\.presentationMode) var presentationMode
    @State private var content: String = ""
    @State private var showShare = false

    var body: some View {
        NavigationView {
            ScrollView {
                Text(content)
                    .font(.system(size: 11, design: .monospaced))
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(12)
            }
            .navigationBarTitle("Nhật ký lỗi", displayMode: .inline)
            .navigationBarItems(
                leading: Button("Đóng") { presentationMode.wrappedValue.dismiss() },
                trailing: Button(action: { showShare = true }) {
                    Image(systemName: "square.and.arrow.up")
                }
            )
            .onAppear { content = AppLogger.shared.readLog() }
            .sheet(isPresented: $showShare) {
                ShareSheet(items: [AppLogger.shared.fileURL])
            }
        }
    }
}
