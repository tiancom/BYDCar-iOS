import Foundation

/// Port of the Android `SerialNumberHandler`: decides whether a retail Switch
/// is vulnerable to fusée gelée based on its serial number prefix and range.
enum SerialNumberChecker {

    enum Failure: LocalizedError {
        case empty
        case tooLong
        case unparsable

        var errorDescription: String? {
            switch self {
            case .empty: return "Serial number can't be empty!"
            case .tooLong: return "Maximum length of the serial number is 14 characters!"
            case .unparsable: return "Can't check this serial number!"
            }
        }
    }

    static let maximumLength = 14

    static func check(_ raw: String) -> Result<ConsoleVerdict, Failure> {
        let serial = raw.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        guard !serial.isEmpty else { return .failure(.empty) }
        guard serial.count <= maximumLength else { return .failure(.tooLong) }
        guard let number = trailingNumber(of: serial) else { return .failure(.unparsable) }

        let prefix = String(serial.prefix(4))
        if serial.hasPrefix("XAK") {
            return .success(.possiblyPatched)
        }
        switch prefix {
        case "XAW1": return .success(status(number, 10_000_000_000, 10_074_000_001, 10_075_000_000, 10_120_000_001))
        case "XAW4": return .success(status(number, 40_000_000_000, 40_011_000_001, 40_011_000_000, 40_012_000_001))
        case "XAW7": return .success(status(number, 70_000_000_000, 70_017_800_001, 70_017_800_000, 70_030_000_001))
        case "XAJ1": return .success(status(number, 10_000_000_000, 10_020_000_001, 10_020_000_000, 10_030_000_001))
        case "XAJ4": return .success(status(number, 40_000_000_000, 40_046_000_001, 40_046_000_000, 40_060_000_001))
        case "XAJ7": return .success(status(number, 70_000_000_000, 70_040_000_001, 70_040_000_000, 70_050_000_001))
        case "XAW9": return .success(.possiblyPatched)
        default: return .failure(.unparsable)
        }
    }

    /// `XAW10012345678` -> `10012345678`
    private static func trailingNumber(of serial: String) -> Int64? {
        var index = serial.startIndex
        var digitsStart = serial.endIndex
        var foundLetter = false
        while index < serial.endIndex {
            if serial[index].isLetter {
                foundLetter = true
                digitsStart = serial.index(after: index)
            }
            index = serial.index(after: index)
        }
        guard foundLetter else { return nil }
        let digits = String(serial[digitsStart...])
        guard !digits.isEmpty, digits.allSatisfy(\.isNumber) else { return nil }
        return Int64(digits)
    }

    private static func status(
        _ number: Int64,
        _ notPatchedLower: Int64,
        _ notPatchedUpper: Int64,
        _ possiblyLower: Int64,
        _ patchedLower: Int64
    ) -> ConsoleVerdict {
        if number >= notPatchedLower && number < notPatchedUpper {
            return .notPatched
        }
        if number >= possiblyLower && number < patchedLower {
            return .possiblyPatched
        }
        return .patched
    }

    // MARK: - Information card

    struct Range {
        let prefix: String
        let notPatched: String?
        let possiblyPatched: String?
        let patched: String?
        let note: String?
    }

    static let ranges: [Range] = [
        Range(prefix: "Serials beginning with XAW1",
              notPatched: "XAW10000000000 – XAW10074000000",
              possiblyPatched: "XAW10075000000 – XAW10120000000",
              patched: "XAW10120000000 and higher",
              note: nil),
        Range(prefix: "Serials beginning with XAW4",
              notPatched: "XAW40000000000 – XAW40011000000",
              possiblyPatched: "XAW40011000000 – XAW40012000000",
              patched: "XAW40012000000 and higher",
              note: nil),
        Range(prefix: "Serials beginning with XAW7",
              notPatched: "XAW70000000000 – XAW70017800000",
              possiblyPatched: "XAW70017800000 – XAW70030000000",
              patched: "XAW70030000000 and higher",
              note: nil),
        Range(prefix: "Serials beginning with XAJ1",
              notPatched: "XAJ10000000000 – XAJ10020000000",
              possiblyPatched: "XAJ10020000000 – XAJ10030000000",
              patched: "XAJ10030000000 and higher",
              note: nil),
        Range(prefix: "Serials beginning with XAJ4",
              notPatched: "XAJ40000000000 – XAJ40046000000",
              possiblyPatched: "XAJ40046000000 – XAJ40060000000",
              patched: "XAJ40060000000 and higher",
              note: nil),
        Range(prefix: "Serials beginning with XAJ7",
              notPatched: "XAJ70000000000 – XAJ70040000000",
              possiblyPatched: "XAJ70040000000 – XAJ70050000000",
              patched: "XAJ70050000000 and higher",
              note: nil),
        Range(prefix: "Serials beginning with XAW9",
              notPatched: nil,
              possiblyPatched: nil,
              patched: nil,
              note: "Refurbished units directly from Nintendo, no information, but very possible all of them are patched."),
        Range(prefix: "Serials beginning with XAK",
              notPatched: nil,
              possiblyPatched: nil,
              patched: nil,
              note: "No information is available, since those are only sold in Korea.")
    ]
}
