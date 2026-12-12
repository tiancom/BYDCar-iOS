import Foundation

/// Pure-Swift port of com.qinl.car.pub.bluetooth.LegacyBleFrames.
/// Implements the legacy BYD BLE control frame format (CRC8/CRC32 + fixed headers).
enum LegacyFrames {

    static func crc8(_ data: [UInt8], n: Int? = nil) -> UInt8 {
        let count = min(n ?? data.count, data.count)
        var crc: UInt8 = 0
        for i in 0..<count {
            crc ^= data[i]
            for _ in 0..<8 {
                let high = crc & 0x80
                crc = crc << 1
                if high != 0 { crc ^= 0x07 }
            }
        }
        return crc
    }

    static func crc32(_ data: [UInt8], n: Int? = nil) -> UInt32 {
        let count = min(n ?? data.count, data.count)
        var crc: UInt32 = 0xFFFFFFFF
        for i in 0..<count {
            crc ^= UInt32(data[i])
            for _ in 0..<8 {
                let bit = crc & 1
                crc >>= 1
                if bit != 0 { crc ^= 0xEDB88320 }
            }
        }
        return crc ^ 0xFFFFFFFF
    }

    /// 20-byte user-id frame: header 5B 4D E1, uid11 at offset 3.
    static func userIdFrame(_ uid11: String) -> [UInt8] {
        var f = [UInt8](repeating: 0, count: 20)
        f[0] = 0x5B; f[1] = 0x4D; f[2] = 0xE1
        let bytes = Array(uid11.utf8.prefix(11))
        for (i, b) in bytes.enumerated() { f[3 + i] = b }
        for i in 14..<17 { f[i] = 0xFF }
        f[17] = crc8(f, n: 16)
        f[18] = 0xF5; f[19] = 0xFA
        return f
    }

    /// 20-byte password frame: header 5B 4D E2, pwd14 at offset 3.
    static func pwdFrame(_ pwd14: [UInt8]) -> [UInt8] {
        var f = [UInt8](repeating: 0, count: 20)
        f[0] = 0x5B; f[1] = 0x4D; f[2] = 0xE2
        for (i, b) in pwd14.prefix(14).enumerated() { f[3 + i] = b }
        f[17] = crc8(f, n: 16)
        f[18] = 0xF5; f[19] = 0xFA
        return f
    }

    /// 20-byte control frame: header 5B 4D E5.
    static func ctrlFrame(cmd: Int, seq: Int, uid11: String, pwd14: [UInt8]) -> [UInt8] {
        var f = [UInt8](repeating: 0, count: 20)
        f[0] = 0x5B; f[1] = 0x4D; f[2] = 0xE5
        f[3] = UInt8(truncatingIfNeeded: cmd)
        f[4] = UInt8(truncatingIfNeeded: seq >> 8)
        f[5] = UInt8(truncatingIfNeeded: seq)
        f[6] = cmd == 3 ? 0 : 0xFF
        for i in 7..<13 { f[i] = 0xFF }

        let uid = Array(uid11.utf8.prefix(11))
        var uid11b = [UInt8](repeating: 0, count: 11)
        for (i, b) in uid.enumerated() { uid11b[i] = b }
        var pwd = [UInt8](repeating: 0, count: 14)
        for (i, b) in pwd14.prefix(14).enumerated() { pwd[i] = b }
        let c = crc32(uid11b + pwd)
        f[13] = UInt8(truncatingIfNeeded: c >> 24)
        f[14] = UInt8(truncatingIfNeeded: c >> 16)
        f[15] = UInt8(truncatingIfNeeded: c >> 8)
        f[16] = UInt8(truncatingIfNeeded: c)
        f[17] = crc8(f, n: 16)
        f[18] = 0xF5; f[19] = 0xFA
        return f
    }

    static func hex(_ s: String) -> [UInt8] {
        var out: [UInt8] = []
        var idx = s.startIndex
        while idx < s.endIndex {
            let next = s.index(idx, offsetBy: 2, limitedBy: s.endIndex) ?? s.endIndex
            let piece = String(s[idx..<next])
            if let b = UInt8(piece, radix: 16) { out.append(b) }
            idx = next
        }
        return out
    }

    static func hexOf(_ bytes: [UInt8]) -> String {
        bytes.map { String(format: "%02x", $0) }.joined()
    }
}

/// Control codes. In the Android build these come from the native JniBtLib; the
/// legacy values below are the stable BYD control codes used by the legacy frames.
enum ControlCode {
    static let turnOnAC      = 0x21
    static let turnOffAC     = 0x22
    static let lock          = 0x01
    static let unlockFourDoor = 0x02
    static let openTrunk     = 0x0C
    static let closeTrunk    = 0x0D
    static let riseWindow    = 0x05
    static let flashLight    = 0x0A
    static let searchCar     = 0x09
    static let startEngine   = 0x03
    static let stallVehicle  = 0x04

    static func forAction(_ action: String) -> Int? {
        switch action {
        case "lock": return lock
        case "unlock": return unlockFourDoor
        case "ac_on": return turnOnAC
        case "ac_off": return turnOffAC
        case "trunk_open": return openTrunk
        case "trunk_close": return closeTrunk
        case "windows": return riseWindow
        case "flash": return flashLight
        case "find": return searchCar
        case "start": return startEngine
        case "off": return stallVehicle
        case "air_vent": return riseWindow
        default: return nil
        }
    }
}
