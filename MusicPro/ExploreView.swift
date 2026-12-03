import SwiftUI

/// Tab Kham pha: Thinh hanh / Nhac moi / Nhac hot (theo quoc gia o tab Them).
struct ExploreView: View {
    @EnvironmentObject var player: PlayerManager
    @EnvironmentObject var library: LibraryStore
    @EnvironmentObject var settings: SettingsStore

    @State private var segment = 0 // 0 thinh hanh, 1 nhac moi, 2 nhac hot
    @State private var cache: [String: [Track]] = [:]
    @State private var loadingKey: String?
    @State private var pickerTrack: Track?

    private let segments = ["Thịnh hành", "Nhạc mới", "Nhạc hot"]

    var body: some View {
        NavigationView {
            VStack(spacing: 0) {
                Picker("Mục", selection: $segment) {
                    ForEach(0..<segments.count) { index in
                        Text(segments[index]).tag(index)
                    }
                }
                .pickerStyle(SegmentedPickerStyle())
                .padding(.horizontal, 16)
                .padding(.vertical, 10)
                .onChange(of: segment) { _ in loadIfNeeded() }

                List {
                    let tracks = cache[currentKey] ?? []
                    if loadingKey == currentKey {
                        HStack {
                            Spacer()
                            ProgressView()
                            Spacer()
                        }
                    } else if tracks.isEmpty {
                        Text("Chưa tải được danh sách. Kiểm tra mạng rồi chọn lại mục này nhé.")
                            .foregroundColor(Color.gray)
                            .font(.system(size: 13.5))
                    } else {
                        ForEach(Array(tracks.enumerated()), id: \.element.id) { pair in
                            Button(action: { player.play(track: pair.element, in: tracks) }) {
                                TrackRow(track: pair.element,
                                         isCurrent: player.currentTrack?.id == pair.element.id,
                                         rank: segment == 0 ? pair.offset + 1 : nil,
                                         onMore: { pickerTrack = pair.element })
                            }
                            .buttonStyle(PlainButtonStyle())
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
                .listStyle(PlainListStyle())
            }
            .navigationBarTitle("Khám phá")
        }
        .navigationViewStyle(StackNavigationViewStyle())
        .onAppear { loadIfNeeded() }
        .onChange(of: settings.country) { _ in
            cache = [:]
            loadIfNeeded()
        }
        .sheet(item: $pickerTrack) { track in
            PlaylistPickerView(track: track).environmentObject(library)
        }
    }

    private var currentKind: Innertube.ExploreKind {
        switch segment {
        case 1: return .newReleases
        case 2: return .hot
        default: return .trending
        }
    }

    private var currentKey: String {
        "\(currentKind.rawValue)-\(settings.country)"
    }

    private func loadIfNeeded() {
        let key = currentKey
        guard cache[key] == nil, loadingKey != key else { return }
        loadingKey = key
        Innertube.shared.explore(kind: currentKind, country: settings.country) { result in
            DispatchQueue.main.async {
                loadingKey = nil
                if case .success(let tracks) = result {
                    cache[key] = tracks
                } else {
                    cache[key] = []
                }
            }
        }
    }
}
