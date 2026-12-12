import Combine
import Foundation

/// Lightweight wrapper around `UserDefaults`, mirroring the Android
/// `PreferencesHandler` (same keys, same defaults).
@MainActor
final class Preferences: ObservableObject {

    private enum Keys {
        static let theme = "appearance_theme_mode"
        static let autoInjectorEnabled = "auto_injector_enable"
        static let autoInjectorPayload = "auto_injector_payload"
        static let hideBundledPayloads = "payloads_hide"
        static let bridgeURL = "rcm_bridge_url"
        static let bridgeToken = "rcm_bridge_token"
    }

    private let defaults: UserDefaults

    @Published var theme: AppTheme {
        didSet { defaults.set(theme.rawValue, forKey: Keys.theme) }
    }

    @Published var autoInjectorEnabled: Bool {
        didSet { defaults.set(autoInjectorEnabled, forKey: Keys.autoInjectorEnabled) }
    }

    @Published var autoInjectorPayload: String? {
        didSet {
            if let autoInjectorPayload {
                defaults.set(autoInjectorPayload, forKey: Keys.autoInjectorPayload)
            } else {
                defaults.removeObject(forKey: Keys.autoInjectorPayload)
            }
        }
    }

    @Published var hideBundledPayloads: Bool {
        didSet { defaults.set(hideBundledPayloads, forKey: Keys.hideBundledPayloads) }
    }

    @Published var bridgeURLString: String {
        didSet { defaults.set(bridgeURLString, forKey: Keys.bridgeURL) }
    }

    @Published var bridgeToken: String {
        didSet { defaults.set(bridgeToken, forKey: Keys.bridgeToken) }
    }

    var bridgeURL: URL? {
        let trimmed = bridgeURLString.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }
        guard let url = URL(string: trimmed), let scheme = url.scheme?.lowercased(), scheme == "http" || scheme == "https" else {
            return nil
        }
        return url
    }

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        theme = AppTheme(rawValue: defaults.string(forKey: Keys.theme) ?? "") ?? .system
        autoInjectorEnabled = defaults.bool(forKey: Keys.autoInjectorEnabled)
        autoInjectorPayload = defaults.string(forKey: Keys.autoInjectorPayload)
        hideBundledPayloads = defaults.bool(forKey: Keys.hideBundledPayloads)
        bridgeURLString = defaults.string(forKey: Keys.bridgeURL) ?? ""
        bridgeToken = defaults.string(forKey: Keys.bridgeToken) ?? ""
    }
}
