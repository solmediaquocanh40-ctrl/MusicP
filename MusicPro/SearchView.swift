import SwiftUI
import UIKit

/// Tab Tim kiem: tim bai tren YouTube Music (co goi y khi go), chu de,
/// nhap playlist YouTube bang link. Thinh hanh/Nhac moi/Nhac hot o tab Kham pha.
struct SearchView: View {
    @EnvironmentObject var player: PlayerManager
    @EnvironmentObject var library: LibraryStore
    @EnvironmentObject var settings: SettingsStore

    @State private var query: String = ""
    @State private var results: [Track] = []
    @State private var isSearching = false
    @State private var searched = false
    @State private var searchError: String?

    @State private var suggestions: [String] = []
    @State private var isEditing = false
    @State private var suggestionWork: DispatchWorkItem?

    // Chong tim kiem GOI DOI: doSearch co 4 diem goi (onCommit cua o nhap,
    // nut "Tim", cham goi y, cham chu de) - mot thao tac co the kich hoat
    // hai diem lien tiep (log 1.0.2 thay SEARCH cung mot tu khoa 2 lan cach
    // nhau 1 giay). Guard: cung tu khoa trong vong 1.5 giay thi bo qua.
    @State private var lastSearchKeyword: String = ""
    @State private var lastSearchDate: Date = .distantPast

    @State private var importLink: String = ""
    @State private var isImporting = false
    @State private var importMessage: String?

    @State private var pickerTrack: Track?

    private let topics = ["Nhạc trẻ", "K-Pop", "US-UK", "Lofi", "Rap Việt", "Bolero", "Nhạc Trịnh", "EDM"]

    var body: some View {
        NavigationView {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    searchBar
                    if isEditing && !suggestions.isEmpty {
                        suggestionsList
                    }
                    importCard
                    topicsRow
                    if isSearching {
                        HStack {
                            Spacer()
                            ProgressView()
                            Spacer()
                        }
                        .padding(.top, 24)
                    } else if !results.isEmpty {
                        resultsSection
                    } else if searched, let message = searchError {
                        Text(message)
                            .foregroundColor(Color.red)
                            .font(.system(size: 13.5))
                    }
                    if player.currentTrack != nil {
                        Spacer().frame(height: 64)
                    }
                }
                .padding(16)
            }
            .navigationBarTitle("Tìm kiếm")
        }
        .navigationViewStyle(StackNavigationViewStyle())
        .sheet(item: $pickerTrack) { track in
            PlaylistPickerView(track: track).environmentObject(library)
        }
    }

    // MARK: - Sections

    private var searchBar: some View {
        HStack(spacing: 8) {
            Image(systemName: "magnifyingglass")
                .foregroundColor(Color.gray)
            TextField("Tìm bài hát, ca sĩ...", text: $query, onEditingChanged: { editing in
                isEditing = editing
                if editing { scheduleSuggestions() }
            }, onCommit: doSearch)
                .font(.system(size: 15))
                .onChange(of: query) { _ in scheduleSuggestions() }
            if !query.isEmpty {
                Button(action: { query = ""; results = []; searched = false; suggestions = [] }) {
                    Image(systemName: "xmark.circle.fill")
                        .foregroundColor(Color.gray)
                }
                .buttonStyle(PlainButtonStyle())
            }
            Button("Tìm", action: doSearch)
                .font(.system(size: 15, weight: .semibold))
                .foregroundColor(Color(red: 0.486, green: 0.227, blue: 0.929))
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 11)
        .background(Color(red: 0.937, green: 0.925, blue: 0.980))
        .cornerRadius(12)
    }

    private var suggestionsList: some View {
        VStack(alignment: .leading, spacing: 0) {
            ForEach(suggestions, id: \.self) { suggestion in
                Button(action: {
                    query = suggestion
                    doSearch()
                }) {
                    HStack(spacing: 10) {
                        Image(systemName: "magnifyingglass")
                            .font(.system(size: 13))
                            .foregroundColor(Color.gray)
                        Text(suggestion)
                            .font(.system(size: 14.5))
                            .foregroundColor(Color.primary)
                            .lineLimit(1)
                        Spacer()
                        Image(systemName: "arrow.up.left")
                            .font(.system(size: 12))
                            .foregroundColor(Color.gray)
                    }
                    .padding(.vertical, 9)
                }
                .buttonStyle(PlainButtonStyle())
                Divider()
            }
        }
    }

    private func scheduleSuggestions() {
        suggestionWork?.cancel()
        let keyword = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard isEditing, keyword.count >= 1 else {
            suggestions = []
            return
        }
        let work = DispatchWorkItem {
            Innertube.shared.suggestions(query: keyword) { list in
                DispatchQueue.main.async {
                    suggestions = list.filter { $0.lowercased() != keyword.lowercased() }
                }
            }
        }
        suggestionWork = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.35, execute: work)
    }

    private var importCard: some View {
        VStack(alignment: .leading, spacing: 9) {
            HStack {
                Image(systemName: "link")
                Text("Nhập playlist YouTube")
                    .font(.system(size: 15, weight: .bold))
            }
            .foregroundColor(Color.white)
            Text("Dán link playlist YouTube / YouTube Music, app tự tải hết bài về thành playlist của anh.")
                .font(.system(size: 12.5))
                .foregroundColor(Color.white.opacity(0.85))
            HStack(spacing: 8) {
                TextField("Dán link playlist...", text: $importLink)
                    .font(.system(size: 13.5))
                    .padding(.horizontal, 10)
                    .padding(.vertical, 8)
                    .background(Color.white)
                    .cornerRadius(8)
                Button(action: doImport) {
                    if isImporting {
                        ProgressView()
                    } else {
                        Text("Nhập")
                            .font(.system(size: 14, weight: .bold))
                            .foregroundColor(Color(red: 0.365, green: 0.129, blue: 0.714))
                    }
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 8)
                .background(Color.white)
                .cornerRadius(8)
                .disabled(isImporting || importLink.isEmpty)
            }
            if let message = importMessage {
                Text(message)
                    .font(.system(size: 12.5, weight: .semibold))
                    .foregroundColor(Color.white)
            }
        }
        .padding(14)
        .background(LinearGradient(gradient: Gradient(colors: [
            Color(red: 0.486, green: 0.227, blue: 0.929),
            Color(red: 0.365, green: 0.129, blue: 0.714)
        ]), startPoint: .topLeading, endPoint: .bottomTrailing))
        .cornerRadius(14)
    }

    private var topicsRow: some View {
        VStack(alignment: .leading, spacing: 9) {
            Text("Chủ đề")
                .font(.system(size: 16, weight: .bold))
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(topics, id: \.self) { topic in
                        Button(action: {
                            query = topic
                            doSearch()
                        }) {
                            Text(topic)
                                .font(.system(size: 13, weight: .semibold))
                                .foregroundColor(Color(red: 0.365, green: 0.129, blue: 0.714))
                                .padding(.horizontal, 13)
                                .padding(.vertical, 7)
                                .background(Color(red: 0.929, green: 0.882, blue: 0.996))
                                .cornerRadius(16)
                        }
                        .buttonStyle(PlainButtonStyle())
                    }
                }
            }
        }
    }

    private var resultsSection: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("Kết quả (\(results.count) bài)")
                .font(.system(size: 16, weight: .bold))
            ForEach(results) { track in
                Button(action: { player.play(track: track, in: results) }) {
                    TrackRow(track: track,
                             isCurrent: player.currentTrack?.id == track.id,
                             onMore: { pickerTrack = track })
                }
                .buttonStyle(PlainButtonStyle())
                Divider()
            }
        }
    }

    // MARK: - Actions

    private func doSearch() {
        let keyword = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !keyword.isEmpty else { return }
        if keyword == lastSearchKeyword, Date().timeIntervalSince(lastSearchDate) < 1.5 {
            return // lan goi trung trong 1.5 giay: bo qua, tranh SEARCH doi
        }
        lastSearchKeyword = keyword
        lastSearchDate = Date()
        UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)
        isEditing = false
        suggestions = []
        isSearching = true
        searchError = nil
        Innertube.shared.search(query: keyword) { result in
            DispatchQueue.main.async {
                isSearching = false
                searched = true
                switch result {
                case .success(let tracks):
                    results = tracks
                    if tracks.isEmpty {
                        searchError = "Không tìm thấy bài nào cho \"\(keyword)\""
                    }
                case .failure:
                    results = []
                    searchError = "Tìm kiếm thất bại. Kiểm tra mạng rồi thử lại nhé."
                }
            }
        }
    }

    private func doImport() {
        guard let playlistId = Innertube.extractPlaylistId(from: importLink) else {
            importMessage = "Link chưa đúng: cần link có dạng .../playlist?list=..."
            return
        }
        isImporting = true
        importMessage = nil
        Innertube.shared.fetchPlaylist(id: playlistId) { result in
            DispatchQueue.main.async {
                isImporting = false
                switch result {
                case .success(let payload):
                    if payload.tracks.isEmpty {
                        importMessage = "Playlist này không đọc được bài nào (có thể là playlist riêng tư)"
                    } else {
                        library.createPlaylist(name: payload.title, tracks: payload.tracks)
                        importMessage = "Đã nhập \(payload.tracks.count) bài vào playlist \"\(payload.title)\" ở tab Playlist"
                        importLink = ""
                    }
                case .failure:
                    importMessage = "Nhập thất bại. Kiểm tra mạng/link rồi thử lại nhé."
                }
            }
        }
    }
}
