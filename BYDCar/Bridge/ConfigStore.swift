import Foundation

/// Mirrors the Android SharedPreferences store (CredentialManager + BleRuntime + AdvancedConfig).
/// Everything is a string, exactly as the JS bridge expects.
final class ConfigStore {
    static let shared = ConfigStore()
    private let defaults = UserDefaults.standard
    private let queue = DispatchQueue(label: "qinl.config", attributes: .concurrent)

    private init() {}

    func get(_ key: String, _ fallback: String = "") -> String {
        var result = fallback
        queue.sync { result = defaults.string(forKey: key) ?? fallback }
        return result
    }

    func set(_ key: String, _ value: String) {
        queue.async(flags: .barrier) { self.defaults.set(value, forKey: key) }
    }

    func bool(_ key: String, _ fallback: Bool = false) -> Bool {
        let v = get(key)
        if v.isEmpty { return fallback }
        return v == "1" || v.lowercased() == "true"
    }

    func int(_ key: String, _ fallback: Int = 0) -> Int {
        let v = get(key)
        return Int(v) ?? fallback
    }

    func remove(_ key: String) {
        queue.async(flags: .barrier) { self.defaults.removeObject(forKey: key) }
    }

    func allKeys() -> [String] {
        var keys: [String] = []
        queue.sync { keys = Array(defaults.dictionaryRepresentation().keys) }
        return keys.filter { !$0.hasPrefix("Apple") && !$0.hasPrefix("NS") && !$0.hasPrefix("com.apple") }
    }

    func exportJSON() -> String {
        var dict: [String: String] = [:]
        queue.sync {
            for (k, v) in defaults.dictionaryRepresentation() {
                if k.hasPrefix("Apple") || k.hasPrefix("NS") || k.hasPrefix("com.apple") { continue }
                if let s = v as? String { dict[k] = s }
                else if let n = v as? NSNumber { dict[k] = n.stringValue }
            }
        }
        return dict.toJSONString()
    }

    func importJSON(_ json: String) {
        guard let data = json.data(using: .utf8),
              let obj = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else { return }
        queue.async(flags: .barrier) {
            for (k, v) in obj {
                if let s = v as? String { self.defaults.set(s, forKey: k) }
                else { self.defaults.set(String(describing: v), forKey: k) }
            }
        }
    }
}

extension Dictionary where Key == String, Value == String {
    func toJSONString() -> String {
        guard let data = try? JSONSerialization.data(withJSONObject: self, options: []),
              let s = String(data: data, encoding: .utf8) else { return "{}" }
        return s
    }
}
