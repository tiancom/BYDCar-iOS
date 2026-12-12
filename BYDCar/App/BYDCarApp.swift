import SwiftUI

@main
struct BYDCarApp: App {
    @StateObject private var settings = AppSettings()
    @Environment(\.scenePhase) private var scenePhase

    var body: some Scene {
        WindowGroup {
            WebViewControllerRepresentable()
                .environmentObject(settings)
                .preferredColorScheme(settings.colorScheme)
                .onChange(of: scenePhase) { phase in
                    if phase == .active {
                        ConfigStore.shared.set("last_start_at", "\(Int(Date().timeIntervalSince1970))")
                        let n = ConfigStore.shared.int("launches", 0) + 1
                        ConfigStore.shared.set("launches", "\(n)")
                    }
                }
        }
    }
}

final class AppSettings: ObservableObject {
    @Published var theme: String = ConfigStore.shared.get("theme", "system") {
        didSet { ConfigStore.shared.set("theme", theme); NotificationCenter.default.post(name: .appThemeChanged, object: nil) }
    }

    var colorScheme: ColorScheme? {
        switch theme {
        case "light": return .light
        case "dark": return .dark
        default: return nil
        }
    }
}

struct WebViewControllerRepresentable: UIViewControllerRepresentable {
    func makeUIViewController(context: Context) -> WebViewController {
        WebViewController()
    }
    func updateUIViewController(_ uiViewController: WebViewController, context: Context) {}
}
