import SwiftUI

/// Tab 3 - Them: hen gio tat nhac, quoc gia thinh hanh, mau trinh phat,
/// tat video mac dinh, thong tin phien ban.
struct MoreView: View {
    @EnvironmentObject var player: PlayerManager
    @EnvironmentObject var library: LibraryStore
    @EnvironmentObject var settings: SettingsStore

    private let sleepOptions = [0, 5, 10, 15, 30, 45, 60]

    var body: some View {
        NavigationView {
            Form {
                Section(header: Text("Trình phát")) {
                    Toggle(isOn: $settings.videoDefaultOff) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Tắt video mặc định")
                            Text("Chỉ tải tiếng cho nhẹ máy, mở video khi cần trong trình phát")
                                .font(.system(size: 12))
                                .foregroundColor(Color.gray)
                        }
                    }
                    HStack {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Phát nền khi tắt màn hình")
                            Text("Luôn bật: khoá máy vẫn nghe tiếp, điều khiển ở màn hình khoá")
                                .font(.system(size: 12))
                                .foregroundColor(Color.gray)
                        }
                        Spacer()
                        Image(systemName: "checkmark.circle.fill")
                            .foregroundColor(Color(red: 0.020, green: 0.588, blue: 0.412))
                    }
                    Picker("Hẹn giờ tắt nhạc", selection: sleepBinding) {
                        ForEach(sleepOptions, id: \.self) { minutes in
                            Text(minutes == 0 ? "Tắt" : "\(minutes) phút").tag(minutes)
                        }
                    }
                }

                Section(header: Text("Nội dung")) {
                    Picker("Quốc gia thịnh hành", selection: $settings.country) {
                        ForEach(SettingsStore.countries, id: \.code) { country in
                            Text(country.name).tag(country.code)
                        }
                    }
                    HStack {
                        Text("Ngôn ngữ")
                        Spacer()
                        Text("Tiếng Việt")
                            .foregroundColor(Color.gray)
                    }
                }

                Section(header: Text("Màu trình phát")) {
                    ForEach(PlayerTheme.allCases, id: \.rawValue) { theme in
                        Button(action: { settings.themeRaw = theme.rawValue }) {
                            HStack(spacing: 12) {
                                Circle()
                                    .fill(LinearGradient(gradient: Gradient(colors: [theme.top, theme.bottom]),
                                                         startPoint: .topLeading, endPoint: .bottomTrailing))
                                    .frame(width: 28, height: 28)
                                Text(theme.name)
                                    .foregroundColor(Color.primary)
                                Spacer()
                                if settings.themeRaw == theme.rawValue {
                                    Image(systemName: "checkmark")
                                        .foregroundColor(Color(red: 0.486, green: 0.227, blue: 0.929))
                                }
                            }
                        }
                    }
                }

                Section(header: Text("Dữ liệu")) {
                    Button(action: { library.clearRecents() }) {
                        HStack {
                            Text("Xoá lịch sử nghe gần đây")
                                .foregroundColor(Color.red)
                            Spacer()
                            Text("\(library.recents.count) bài")
                                .foregroundColor(Color.gray)
                        }
                    }
                    .disabled(library.recents.isEmpty)
                }

                Section(footer: Text("Music Pro by AD • Phiên bản 1.0.0\nCài bằng TrollStore • iOS 16.3.1\nNhạc phát trực tuyến từ YouTube, cần có mạng khi nghe.")) {
                    HStack {
                        Text("Phiên bản")
                        Spacer()
                        Text("1.0.0")
                            .foregroundColor(Color.gray)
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
            .navigationBarTitle("Thêm")
        }
        .navigationViewStyle(StackNavigationViewStyle())
    }

    private var sleepBinding: Binding<Int> {
        Binding(
            get: { player.sleepMinutes },
            set: { player.setSleepTimer(minutes: $0) }
        )
    }
}
