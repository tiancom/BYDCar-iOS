import Combine
import Foundation

enum InjectionChannel: String, CaseIterable, Identifiable {
    case usb
    case bridge

    var id: String { rawValue }

    var title: String {
        switch self {
        case .usb: return "USB cable"
        case .bridge: return "Wi-Fi bridge"
        }
    }

    var icon: String {
        switch self {
        case .usb: return "cable.connector"
        case .bridge: return "wifi.router"
        }
    }
}

/// Result of the platform capability probe for direct cable injection.
struct USBCapability {
    let isAvailable: Bool
    let summary: String
    let explanation: String
}

/// Drives the injection pipeline. The Android build opens the RCM device
/// through `UsbManager`, claims interface 0 and runs the fusée gelée sequence;
/// iOS offers no such API, so the USB channel reports a hard platform limit and
/// the bridge channel (a helper host on the same network) does the real work.
@MainActor
final class InjectionEngine: ObservableObject {

    enum State: Equatable {
        case idle
        case running(String, Double)
        case succeeded
        case failed(String)
    }

    /// Probed once at launch. Kept as data rather than a hard-coded `false` so a
    /// single place can be patched if Apple ever ships a USB host API.
    static let usb = USBCapability(
        isAvailable: false,
        summary: "Unavailable on iPhone",
        explanation: """
        The Android build claims interface 0 of the RCM device (USB 0955:7321), \
        streams the intermezzo + payload with bulk transfers and triggers the \
        stack smash through a usbfs ioctl on the device file descriptor.

        iOS gives third-party apps no host-side USB access at all: there is no \
        public equivalent of UsbManager, ExternalAccessory only talks to \
        MFi-certified accessories, and DriverKit exists on macOS only. This is a \
        platform restriction — it applies to App Store apps and to sideloaded \
        IPAs alike, with or without a developer certificate.

        Use the Wi-Fi bridge channel instead: a helper on your computer holds the \
        USB link to the console while the phone stays the payload library.
        """
    )

    @Published private(set) var state: State = .idle

    let logs: LogStore

    init(logs: LogStore) {
        self.logs = logs
    }

    var isRunning: Bool {
        if case .running = state { return true }
        return false
    }

    func reset() {
        state = .idle
    }

    func inject(payload: Payload, channel: InjectionChannel, bridgeURL: URL?, token: String) async {
        guard !isRunning else { return }
        logs.info("Triggering selected payload!")

        switch channel {
        case .usb:
            logs.error("USB host access is not available on iOS. Aborting injection.")
            state = .failed("Direct USB injection is not possible on iPhone.")

        case .bridge:
            guard let bridgeURL else {
                logs.error("RCM bridge address is not configured. Aborting injection.")
                state = .failed("Set the RCM bridge address in Settings first.")
                return
            }
            let client = BridgeClient(baseURL: bridgeURL, token: token)
            state = .running("Contacting bridge", 0.08)
            logs.info("Bridge endpoint: \(bridgeURL.absoluteString)")

            do {
                let info = try await client.ping()
                var handshake = "Bridge ready"
                if let platform = info.platform { handshake += " · \(platform)" }
                if let version = info.version { handshake += " · v\(version)" }
                logs.info(handshake)
                if let device = info.device {
                    logs.info("USB device connected: \(device)")
                }

                state = .running("Reading payload", 0.25)
                let data = try Data(contentsOf: payload.url)
                logs.info("Read \(data.count) bytes from payload file!")

                state = .running("Sending payload", 0.5)
                let response = try await client.inject(payload: data, fileName: payload.fileName)
                response.log?.forEach { logs.info($0) }

                state = .running("Finishing up", 0.92)
                if response.ok {
                    logs.info("Sent \(data.count) bytes")
                    logs.info("Exploit triggered!")
                    state = .succeeded
                } else {
                    let message = response.message ?? "Unknown error"
                    logs.error("Injection failed: \(message)")
                    state = .failed(message)
                }
            } catch {
                logs.error("Error occurred: \(error.localizedDescription)")
                state = .failed(error.localizedDescription)
            }
        }
    }
}
