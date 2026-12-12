import SwiftUI

@main
struct RekadoApp: App {

    @StateObject private var preferences: Preferences
    @StateObject private var logs: LogStore
    @StateObject private var library: PayloadLibrary
    @StateObject private var engine: InjectionEngine

    init() {
        let logs = LogStore()
        let preferences = Preferences()
        _logs = StateObject(wrappedValue: logs)
        _preferences = StateObject(wrappedValue: preferences)
        _library = StateObject(wrappedValue: PayloadLibrary(logs: logs))
        _engine = StateObject(wrappedValue: InjectionEngine(logs: logs))
    }

    var body: some Scene {
        WindowGroup {
            RootView()
                .environmentObject(preferences)
                .environmentObject(logs)
                .environmentObject(library)
                .environmentObject(engine)
                .tint(Palette.accent)
                .preferredColorScheme(preferences.theme.colorScheme)
        }
    }
}
