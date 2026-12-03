import SwiftUI

struct ContentView: View {
    @EnvironmentObject var player: PlayerManager
    @EnvironmentObject var library: LibraryStore
    @EnvironmentObject var settings: SettingsStore
    @State private var tab = 0
    @State private var showPlayer = false

    var body: some View {
        ZStack(alignment: .bottom) {
            TabView(selection: $tab) {
                PlaylistsView()
                    .tabItem {
                        Image(systemName: "music.note.list")
                        Text("Playlist")
                    }
                    .tag(0)
                ExploreView()
                    .tabItem {
                        Image(systemName: "flame")
                        Text("Khám phá")
                    }
                    .tag(1)
                SearchView()
                    .tabItem {
                        Image(systemName: "magnifyingglass")
                        Text("Tìm kiếm")
                    }
                    .tag(2)
                MoreView()
                    .tabItem {
                        Image(systemName: "ellipsis.circle")
                        Text("Thêm")
                    }
                    .tag(3)
            }
            .accentColor(Color(red: 0.486, green: 0.227, blue: 0.929))

            if player.currentTrack != nil && !player.miniPlayerHidden {
                MiniPlayerView(onOpen: { showPlayer = true })
                    .padding(.bottom, 54)
            }
            if player.currentTrack != nil && player.miniPlayerHidden {
                HStack {
                    Spacer()
                    Button(action: { player.miniPlayerHidden = false }) {
                        Image(systemName: "music.note")
                            .font(.system(size: 17, weight: .bold))
                            .foregroundColor(Color.white)
                            .frame(width: 46, height: 46)
                            .background(settings.theme.gradient)
                            .clipShape(Circle())
                            .shadow(color: Color.black.opacity(0.3), radius: 8, x: 0, y: 4)
                    }
                    .buttonStyle(PlainButtonStyle())
                }
                .padding(.trailing, 14)
                .padding(.bottom, 60)
            }
        }
        .onAppear {
            if player.settings == nil {
                player.settings = settings
            }
            if player.onTrackStarted == nil {
                player.onTrackStarted = { track in
                    library.addRecent(track)
                }
            }
        }
        .sheet(isPresented: $showPlayer) {
            PlayerView()
                .environmentObject(player)
                .environmentObject(library)
                .environmentObject(settings)
        }
    }
}
