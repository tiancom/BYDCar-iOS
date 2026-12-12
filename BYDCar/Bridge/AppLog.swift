import Foundation

final class AppLog {
    static let shared = AppLog()
    private let queue = DispatchQueue(label: "qinl.log")
    private let fileURL: URL
    private var lines: [String] = []
    private let bootAt = Date()

    init() {
        let dir = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
        fileURL = dir.appendingPathComponent("qinl-runtime.log")
        if let text = try? String(contentsOf: fileURL, encoding: .utf8) {
            lines = text.components(separatedBy: "\n").filter { !$0.isEmpty }.suffix(2000)
        }
    }

    func add(_ message: String) {
        let fmt = DateFormatter()
        fmt.dateFormat = "MM-dd HH:mm:ss"
        let line = "[\(fmt.string(from: Date()))] \(message)"
        queue.async {
            self.lines.append(line)
            if self.lines.count > 2000 { self.lines = Array(self.lines.suffix(2000)) }
            try? self.lines.joined(separator: "\n").write(to: self.fileURL, atomically: true, encoding: .utf8)
        }
    }

    func tail(_ n: Int = 300) -> String {
        var result = ""
        queue.sync { result = Array(lines.suffix(n)).joined(separator: "\n") }
        return result
    }

    func clear() {
        queue.async {
            self.lines.removeAll()
            try? "".write(to: self.fileURL, atomically: true, encoding: .utf8)
        }
    }

    func bootElapsedMs() -> Int {
        Int(Date().timeIntervalSince(bootAt) * 1000)
    }
}
