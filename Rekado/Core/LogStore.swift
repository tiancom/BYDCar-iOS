import Combine
import Foundation

/// In-memory log, mirroring the Android `LoginUtils` singleton. Entries are the
/// same strings the Android build writes, so existing user habits carry over.
@MainActor
final class LogStore: ObservableObject {

    @Published private(set) var entries: [LogEntry] = []

    private let limit = 500

    init() {
        info("Application started!")
    }

    func info(_ message: String) {
        append(.info, message)
    }

    func error(_ message: String) {
        append(.error, message)
    }

    func clear() {
        entries.removeAll()
        info("Logs cleared!")
    }

    private func append(_ level: LogEntry.Level, _ message: String) {
        entries.append(LogEntry(date: Date(), level: level, message: message))
        if entries.count > limit {
            entries.removeFirst(entries.count - limit)
        }
    }
}
