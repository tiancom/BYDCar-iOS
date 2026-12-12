import Combine
import CryptoKit
import Foundation

enum PayloadError: LocalizedError {
    case invalidFile
    case emptyNameOrURL
    case downloadFailed(String)

    var errorDescription: String? {
        switch self {
        case .invalidFile:
            return "Selected payload can not be added!"
        case .emptyNameOrURL:
            return "The name or URL should not be empty!"
        case .downloadFailed(let reason):
            return "An unexpected error has occurred. Please try again later. (\(reason))"
        }
    }
}

/// Owns the payload folder (`Documents/Payloads`), mirrors the Android
/// `PayloadsHandler` + `StorageHandler` pair.
@MainActor
final class PayloadLibrary: ObservableObject {

    enum UpdateCheck {
        case upToDate
        case available([PayloadCatalog.Entry])
        case failed(String)
    }

    @Published private(set) var payloads: [Payload] = []
    @Published private(set) var versions: [String: String] = [:]
    @Published private(set) var isWorking = false

    let directory: URL

    private let fileManager = FileManager.default
    private let defaults: UserDefaults
    private let logs: LogStore
    private let versionsKey = "rekado.bundled.versions"
    private var catalog: PayloadCatalog?

    init(logs: LogStore, defaults: UserDefaults = .standard) {
        self.logs = logs
        self.defaults = defaults
        let documents = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
        directory = documents.appendingPathComponent("Payloads", isDirectory: true)
        try? FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        catalog = Self.loadBundledCatalog()
        versions = defaults.dictionary(forKey: versionsKey) as? [String: String] ?? [:]
        if versions.isEmpty, let catalog {
            versions = Dictionary(uniqueKeysWithValues: catalog.payloads.map { ($0.title, $0.version) })
            persistVersions()
        }
        seedBundledPayloads()
        refresh()
    }

    // MARK: - Reading

    func refresh() {
        let contents = (try? fileManager.contentsOfDirectory(
            at: directory,
            includingPropertiesForKeys: [.fileSizeKey, .contentModificationDateKey],
            options: [.skipsHiddenFiles]
        )) ?? []

        let items = contents
            .filter { $0.pathExtension.lowercased() == "bin" }
            .map { url -> Payload in
                let values = try? url.resourceValues(forKeys: [.fileSizeKey, .contentModificationDateKey])
                return Payload(
                    fileName: url.lastPathComponent,
                    url: url,
                    version: versions[url.lastPathComponent],
                    size: Int64(values?.fileSize ?? 0),
                    modified: values?.contentModificationDate ?? .distantPast
                )
            }

        let order = catalog?.payloads.map(\.title) ?? []
        payloads = items.sorted { lhs, rhs in
            let left = order.firstIndex(of: lhs.fileName)
            let right = order.firstIndex(of: rhs.fileName)
            switch (left, right) {
            case let (l?, r?): return l < r
            case (.some, nil): return true
            case (nil, .some): return false
            default: return lhs.title.localizedCaseInsensitiveCompare(rhs.title) == .orderedAscending
            }
        }
    }

    func visiblePayloads() -> [Payload] {
        payloads
    }

    func payload(named fileName: String) -> Payload? {
        payloads.first { $0.fileName == fileName }
    }

    func hash(for payload: Payload) -> String? {
        guard let data = try? Data(contentsOf: payload.url) else { return nil }
        return SHA256.hash(data: data).map { String(format: "%02x", $0) }.joined()
    }

    // MARK: - Mutation

    @discardableResult
    func importPayload(from url: URL) throws -> Payload {
        let scoped = url.startAccessingSecurityScopedResource()
        defer { if scoped { url.stopAccessingSecurityScopedResource() } }

        guard url.pathExtension.lowercased() == "bin" else {
            logs.error("Failed to add selected payload!")
            throw PayloadError.invalidFile
        }

        var fileName = url.lastPathComponent
        var destination = directory.appendingPathComponent(fileName)
        if fileManager.fileExists(atPath: destination.path) {
            let base = (fileName as NSString).deletingPathExtension
            fileName = "\(base)-\(Int(Date().timeIntervalSince1970)).bin"
            destination = directory.appendingPathComponent(fileName)
        }

        let data = try Data(contentsOf: url)
        guard !data.isEmpty else {
            logs.error("Failed to add payload: \(fileName)")
            throw PayloadError.invalidFile
        }
        try data.write(to: destination, options: .atomic)
        refresh()
        logs.info("Added new payload: \(fileName)")
        guard let payload = payload(named: fileName) else { throw PayloadError.invalidFile }
        return payload
    }

    func delete(_ payload: Payload) {
        guard !payload.isBundled else { return }
        try? fileManager.removeItem(at: payload.url)
        refresh()
        logs.info("Removed payload: \(payload.fileName)")
    }

    func deleteExternalPayloads() {
        for payload in payloads where !payload.isBundled {
            try? fileManager.removeItem(at: payload.url)
        }
        refresh()
        logs.info("Removed all added payloads!")
    }

    func download(name: String, urlString: String) async throws -> Payload {
        let trimmedName = name.trimmingCharacters(in: .whitespacesAndNewlines)
        let trimmedURL = urlString.trimmingCharacters(in: .whitespacesAndNewlines)

        guard !trimmedName.isEmpty, !trimmedURL.isEmpty,
              let url = URL(string: trimmedURL), url.scheme != nil else {
            throw PayloadError.emptyNameOrURL
        }

        var fileName = trimmedName
        if !fileName.lowercased().hasSuffix(".bin") {
            fileName += ".bin"
        }

        do {
            let (data, response) = try await URLSession.shared.data(from: url)
            guard let http = response as? HTTPURLResponse, (200..<300).contains(http.statusCode), !data.isEmpty else {
                throw PayloadError.downloadFailed("HTTP \((response as? HTTPURLResponse)?.statusCode ?? 0)")
            }
            let destination = directory.appendingPathComponent(fileName)
            try data.write(to: destination, options: .atomic)
            refresh()
            logs.info("Payload \(fileName) downloaded successfully!")
            guard let payload = payload(named: fileName) else { throw PayloadError.downloadFailed("write") }
            return payload
        } catch let error as PayloadError {
            logs.error("Error occurred: \(error.localizedDescription)")
            throw error
        } catch {
            logs.error("Error occurred: \(error.localizedDescription)")
            throw PayloadError.downloadFailed(error.localizedDescription)
        }
    }

    // MARK: - Bundled updates

    func checkForUpdates() async -> UpdateCheck {
        guard let url = URL(string: Links.payloadCatalog) else {
            return .failed("Invalid catalog URL")
        }
        var request = URLRequest(url: url)
        request.timeoutInterval = 20
        request.cachePolicy = .reloadIgnoringLocalCacheData

        do {
            let (data, response) = try await URLSession.shared.data(for: request)
            guard let http = response as? HTTPURLResponse, http.statusCode == 200 else {
                return .failed("HTTP error")
            }
            let remote = try JSONDecoder().decode(PayloadCatalog.self, from: data)
            let pending = remote.payloads.filter { entry in
                (versions[entry.title] ?? "") != entry.version
            }
            return pending.isEmpty ? .upToDate : .available(pending)
        } catch {
            logs.error("Error occurred: \(error.localizedDescription)")
            return .failed(error.localizedDescription)
        }
    }

    func applyUpdates(_ entries: [PayloadCatalog.Entry]) async -> [String] {
        var updated: [String] = []
        for entry in entries {
            guard let url = URL(string: entry.downloadUrl) else { continue }
            do {
                let (data, _) = try await URLSession.shared.data(from: url)
                guard !data.isEmpty else { continue }
                try data.write(to: directory.appendingPathComponent(entry.title), options: .atomic)
                versions[entry.title] = entry.version
                updated.append(entry.title)
                logs.info("Payload \(entry.title) downloaded successfully!")
            } catch {
                logs.error("Error occurred: \(error.localizedDescription)")
            }
        }
        persistVersions()
        refresh()
        return updated
    }

    // MARK: - Private

    private func persistVersions() {
        defaults.set(versions, forKey: versionsKey)
    }

    private func seedBundledPayloads() {
        guard let catalog else { return }
        for entry in catalog.payloads {
            let destination = directory.appendingPathComponent(entry.title)
            guard !fileManager.fileExists(atPath: destination.path) else { continue }
            let name = (entry.title as NSString).deletingPathExtension
            guard let source = Bundle.main.url(forResource: name, withExtension: "bin", subdirectory: "Payloads") else {
                continue
            }
            try? fileManager.copyItem(at: source, to: destination)
        }
    }

    private static func loadBundledCatalog() -> PayloadCatalog? {
        guard let url = Bundle.main.url(forResource: "payloads-index", withExtension: "json", subdirectory: "Payloads"),
              let data = try? Data(contentsOf: url) else {
            return nil
        }
        return try? JSONDecoder().decode(PayloadCatalog.self, from: data)
    }
}
