import Foundation
import CommonCrypto

/// Port of the standard-crypto parts of BydCrypto / WatchCipher.
/// The cloud endpoints come from the original APK (dilinksuperappserver-cn.byd.auto).
enum CloudCrypto {
    static func md5Hex(_ s: String) -> String {
        let d = Array(s.utf8)
        var digest = [UInt8](repeating: 0, count: Int(CC_MD5_DIGEST_LENGTH))
        CC_MD5(d, CC_LONG(d.count), &digest)
        return digest.map { String(format: "%02x", $0) }.joined()
    }

    static func sha256Hex(_ s: String) -> String {
        let d = Array(s.utf8)
        var digest = [UInt8](repeating: 0, count: Int(CC_SHA256_DIGEST_LENGTH))
        CC_SHA256(d, CC_LONG(d.count), &digest)
        return digest.map { String(format: "%02x", $0) }.joined()
    }

    static func hmacSHA256Hex(_ text: String, key: String) -> String {
        let keyBytes = Array(key.utf8)
        let msg = Array(text.utf8)
        var mac = [UInt8](repeating: 0, count: Int(CC_SHA256_DIGEST_LENGTH))
        CCHmac(CCHmacAlgorithm(kCCHmacAlgSHA256), keyBytes, keyBytes.count, msg, msg.count, &mac)
        return mac.map { String(format: "%02x", $0) }.joined()
    }

    static func aesCBCHexEncrypt(_ plain: String, keyHex: String) -> String? {
        guard let key = hex(keyHex), key.count == 16 || key.count == 24 || key.count == 32 else { return nil }
        let data = Array(plain.utf8)
        let blockSize = kCCBlockSizeAES128
        let paddedLen = data.count + blockSize - (data.count % blockSize)
        var out = [UInt8](repeating: 0, count: paddedLen)
        var iv = [UInt8](repeating: 0, count: blockSize)
        var outLen = 0
        let status = key.withUnsafeBytes { keyBuf in
            data.withUnsafeBytes { dataBuf in
                out.withUnsafeMutableBytes { outBuf in
                    iv.withUnsafeMutableBytes { ivBuf in
                        CCCrypt(CCOperation(kCCEncrypt), CCAlgorithm(kCCAlgorithmAES),
                                CCOptions(kCCOptionPKCS7Padding),
                                keyBuf.baseAddress, key.count, ivBuf.baseAddress,
                                dataBuf.baseAddress, data.count, outBuf.baseAddress, paddedLen, &outLen)
                    }
                }
            }
        }
        guard status == kCCSuccess else { return nil }
        return Array(out.prefix(outLen)).map { String(format: "%02x", $0) }.joined()
    }

    static func hex(_ s: String) -> [UInt8]? {
        guard s.count % 2 == 0 else { return nil }
        var out: [UInt8] = []
        var idx = s.startIndex
        while idx < s.endIndex {
            let next = s.index(idx, offsetBy: 2)
            guard let b = UInt8(s[idx..<next], radix: 16) else { return nil }
            out.append(b); idx = next
        }
        return out
    }
}

/// Thin HTTP layer for the BYD cloud endpoints used by the original app.
final class CloudClient {
    static let shared = CloudClient()

    private let base = "https://dilinksuperappserver-cn.byd.auto"
    private let cfg = ConfigStore.shared

    func request(path: String, method: String = "POST",
                 params: [String: String]? = nil,
                 completion: @escaping (Result<[String: Any], Error>) -> Void) {
        guard let url = URL(string: base + path) else {
            completion(.failure(NSError(domain: "bad url", code: -1, userInfo: nil))); return
        }
        var req = URLRequest(url: url)
        req.httpMethod = method
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        req.setValue("BYD-iOS/3.26.209", forHTTPHeaderField: "User-Agent")
        if let params = params, let body = try? JSONSerialization.data(withJSONObject: params, options: []) {
            req.httpBody = body
        }
        URLSession.shared.dataTask(with: req) { data, resp, err in
            if let err = err { completion(.failure(err)); return }
            guard let data = data,
                  let obj = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any] else {
                completion(.failure(NSError(domain: "bad response", code: -2, userInfo: nil))); return
            }
            completion(.success(obj))
        }.resume()
    }
}
