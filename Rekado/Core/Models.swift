import Foundation
import SwiftUI

// MARK: - Payload

/// A payload is a raw `.bin` file that the Nintendo Switch boot ROM executes
/// when the console is in RCM mode. On iOS the file lives inside
/// `Documents/Payloads`, which is also visible in the Files app.
struct Payload: Identifiable, Hashable {

    let fileName: String
    let url: URL
    var version: String?
    let size: Int64
    let modified: Date

    var id: String { fileName }

    var title: String {
        (fileName as NSString).deletingPathExtension
    }

    var isBundled: Bool {
        Self.bundledFileNames.contains(fileName.lowercased())
    }

    var formattedSize: String {
        ByteCountFormatter.string(fromByteCount: size, countStyle: .file)
    }

    var subtitle: String {
        var parts: [String] = []
        if let version, !version.isEmpty {
            parts.append("v\(version)")
        }
        parts.append(formattedSize)
        parts.append(isBundled ? "Built-in" : "Imported")
        return parts.joined(separator: " · ")
    }

    static let bundledFileNames: Set<String> = ["hekate.bin", "fusee.bin"]
}

// MARK: - Logs

struct LogEntry: Identifiable {

    enum Level {
        case info
        case error
    }

    let id = UUID()
    let date: Date
    let level: Level
    let message: String
}

// MARK: - Appearance

enum AppTheme: String, CaseIterable, Identifiable {
    case system
    case light
    case dark

    var id: String { rawValue }

    var title: String {
        switch self {
        case .system: return "System default"
        case .light: return "Light"
        case .dark: return "Dark"
        }
    }

    /// `nil` lets the system decide, which is what "System default" means.
    var colorScheme: ColorScheme? {
        switch self {
        case .system: return nil
        case .light: return .light
        case .dark: return .dark
        }
    }
}

// MARK: - Serial checker

enum ConsoleVerdict: String {
    case notPatched
    case possiblyPatched
    case patched
    case error

    var title: String {
        switch self {
        case .notPatched: return "Not patched"
        case .possiblyPatched: return "Possibly patched"
        case .patched: return "Patched"
        case .error: return "Can't check this serial number!"
        }
    }
}

// MARK: - Remote payload catalog

struct PayloadCatalog: Decodable {

    struct Entry: Decodable, Identifiable {
        let title: String
        let downloadUrl: String
        let version: String

        var id: String { title }
    }

    let revision: Int
    let payloads: [Entry]
}

// MARK: - External links (mirrors the Android `Links` object)

enum Links {
    static let gitHubProject = "https://github.com/MenosGrante/Rekado"
    static let gitHub = "https://github.com/MenosGrante"
    static let instagram = "https://www.instagram.com/rekunpavlo"
    static let personalSite = "https://pavlorekun.dev"
    static let x = "https://x.com/MenosGrante"
    static let payPal = "https://www.paypal.com/donate/?hosted_button_id=NRGW3HHUNPBVQ"
    static let rcmHelp = "https://switch.hacks.guide/user_guide/rcm/entering_rcm/"
    static let serialCheckerHelp = "https://switch.hacks.guide/user_guide/getting_started/"
    static let payloadCatalog = "https://pavlorekun.dev/payloads/config.json"
}
