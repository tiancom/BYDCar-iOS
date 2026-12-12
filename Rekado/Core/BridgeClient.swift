import Foundation

struct BridgeInfo: Decodable {
    let ok: Bool
    let platform: String?
    let device: String?
    let version: String?
}

struct BridgeInjectResponse: Decodable {
    let ok: Bool
    let message: String?
    let log: [String]?
}

enum BridgeError: LocalizedError {
    case invalidResponse
    case unreachable(String)
    case rejected(String)

    var errorDescription: String? {
        switch self {
        case .invalidResponse:
            return "The bridge returned an unexpected response."
        case .unreachable(let reason):
            return "Can't reach the RCM bridge. (\(reason))"
        case .rejected(let message):
            return "The bridge refused the payload: \(message)"
        }
    }
}

/// Talks to the tiny helper agent in `tools/rcm-bridge` running on a computer
/// that is physically wired to the console. The agent performs the actual
/// fusée gelée handshake over USB; the phone only ships the .bin file.
struct BridgeClient {

    let baseURL: URL
    var token: String = ""

    func ping() async throws -> BridgeInfo {
        var request = makeRequest(path: "ping")
        request.httpMethod = "GET"
        request.timeoutInterval = 8
        return try await send(request, as: BridgeInfo.self)
    }

    func inject(payload: Data, fileName: String) async throws -> BridgeInjectResponse {
        var request = makeRequest(path: "inject")
        request.httpMethod = "POST"
        request.timeoutInterval = 180
        request.setValue("application/octet-stream", forHTTPHeaderField: "Content-Type")
        request.setValue(fileName, forHTTPHeaderField: "X-Payload-Name")
        request.httpBody = payload
        return try await send(request, as: BridgeInjectResponse.self, allowFailureBody: true)
    }

    private func makeRequest(path: String) -> URLRequest {
        var request = URLRequest(url: baseURL.appendingPathComponent(path))
        request.cachePolicy = .reloadIgnoringLocalCacheData
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        if !token.isEmpty {
            request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        }
        return request
    }

    /// `allowFailureBody` keeps the agent's log lines when it answers 4xx/5xx, so
    /// the console in the app still shows what the launcher printed.
    private func send<T: Decodable>(_ request: URLRequest, as type: T.Type, allowFailureBody: Bool = false) async throws -> T {
        do {
            let (data, response) = try await URLSession.shared.data(for: request)
            guard let http = response as? HTTPURLResponse else {
                throw BridgeError.invalidResponse
            }
            let decoded = try? JSONDecoder().decode(T.self, from: data)
            guard (200..<300).contains(http.statusCode) else {
                if allowFailureBody, let decoded {
                    return decoded
                }
                let message = (try? JSONDecoder().decode(BridgeInjectResponse.self, from: data))?.message
                throw BridgeError.rejected(message ?? "HTTP \(http.statusCode)")
            }
            guard let decoded else {
                throw BridgeError.invalidResponse
            }
            return decoded
        } catch let error as BridgeError {
            throw error
        } catch {
            throw BridgeError.unreachable(error.localizedDescription)
        }
    }
}
