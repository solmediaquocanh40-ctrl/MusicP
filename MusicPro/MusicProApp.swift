import SwiftUI

@main
struct MusicProApp: App {
    @StateObject private var player = PlayerManager()
    @StateObject private var library = LibraryStore()
    @StateObject private var settings = SettingsStore()

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environmentObject(player)
                .environmentObject(library)
                .environmentObject(settings)
        }
    }
}
