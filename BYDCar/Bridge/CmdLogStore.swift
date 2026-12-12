import Foundation

final class CmdLogStore {
    static let shared = CmdLogStore()
    private let cfg = ConfigStore.shared

    func append(action: String, via: String, ok: Bool, detail: String = "") {
        var arr = all()
        let fmt = DateFormatter(); fmt.dateFormat = "MM-dd HH:mm:ss"
        arr.append([
            "time": fmt.string(from: Date()),
            "action": action,
            "via": via,
            "ok": ok ? "1" : "0",
            "detail": detail
        ])
        if arr.count > 200 { arr = Array(arr.suffix(200)) }
        cfg.set("cmd_log", arr.toJSONString())
    }

    func all() -> [[String: String]] {
        let s = cfg.get("cmd_log", "[]")
        guard let d = s.data(using: .utf8),
              let arr = try? JSONSerialization.jsonObject(with: d) as? [[String: String]] else { return [] }
        return arr
    }

    func toJSON() -> String {
        let arr = all()
        guard let d = try? JSONSerialization.data(withJSONObject: arr, options: []) else { return "[]" }
        return String(data: d, encoding: .utf8) ?? "[]"
    }

    func clear() { cfg.remove("cmd_log") }
}

extension Array where Element == [String: String] {
    func toJSONString() -> String {
        guard let d = try? JSONSerialization.data(withJSONObject: self, options: []) else { return "[]" }
        return String(data: d, encoding: .utf8) ?? "[]"
    }
}
