import Foundation
import SwiftUI

struct CountryOption {
    let code: String
    let name: String
}

/// Mau sac trinh phat (tab Them > Mau trinh phat). Dung Color(red:green:blue:)
/// vi app chay tu iOS 14 (tranh cac API mau chi co tu iOS 15).
enum PlayerTheme: Int, CaseIterable {
    case purple = 0
    case pink = 1
    case blue = 2
    case green = 3
    case dark = 4

    var name: String {
        switch self {
        case .purple: return "Tím"
        case .pink: return "Hồng"
        case .blue: return "Xanh dương"
        case .green: return "Xanh lá"
        case .dark: return "Đen khói"
        }
    }

    var top: Color {
        switch self {
        case .purple: return Color(red: 0.486, green: 0.227, blue: 0.929)
        case .pink: return Color(red: 0.925, green: 0.282, blue: 0.600)
        case .blue: return Color(red: 0.145, green: 0.388, blue: 0.922)
        case .green: return Color(red: 0.020, green: 0.588, blue: 0.412)
        case .dark: return Color(red: 0.247, green: 0.247, blue: 0.275)
        }
    }

    var bottom: Color {
        switch self {
        case .purple: return Color(red: 0.180, green: 0.063, blue: 0.396)
        case .pink: return Color(red: 0.314, green: 0.027, blue: 0.141)
        case .blue: return Color(red: 0.090, green: 0.145, blue: 0.329)
        case .green: return Color(red: 0.008, green: 0.173, blue: 0.133)
        case .dark: return Color(red: 0.035, green: 0.035, blue: 0.043)
        }
    }

    var gradient: LinearGradient {
        LinearGradient(gradient: Gradient(colors: [top, bottom]),
                       startPoint: .topLeading, endPoint: .bottomTrailing)
    }
}

final class SettingsStore: ObservableObject {
    @Published var videoDefaultOff: Bool {
        didSet { UserDefaults.standard.set(videoDefaultOff, forKey: "videoDefaultOff") }
    }
    /// Phat nen khi tat man hinh: cong tac that, MAC DINH TAT (theo yeu cau cua anh).
    @Published var backgroundPlay: Bool {
        didSet { UserDefaults.standard.set(backgroundPlay, forKey: "backgroundPlay") }
    }
    @Published var country: String {
        didSet { UserDefaults.standard.set(country, forKey: "country") }
    }
    @Published var themeRaw: Int {
        didSet { UserDefaults.standard.set(themeRaw, forKey: "themeRaw") }
    }

    var theme: PlayerTheme { PlayerTheme(rawValue: themeRaw) ?? .purple }

    static let countries: [CountryOption] = [
        CountryOption(code: "VN", name: "Việt Nam"),
        CountryOption(code: "US", name: "Mỹ"),
        CountryOption(code: "KR", name: "Hàn Quốc"),
        CountryOption(code: "JP", name: "Nhật Bản")
    ]

    var countryName: String {
        SettingsStore.countries.first(where: { $0.code == country })?.name ?? "Việt Nam"
    }

    init() {
        let d = UserDefaults.standard
        if d.object(forKey: "videoDefaultOff") == nil {
            self.videoDefaultOff = true
        } else {
            self.videoDefaultOff = d.bool(forKey: "videoDefaultOff")
        }
        self.country = d.string(forKey: "country") ?? "VN"
        self.themeRaw = d.integer(forKey: "themeRaw")
        self.backgroundPlay = d.bool(forKey: "backgroundPlay") // chua tung bat = false (mac dinh TAT)
    }
}
