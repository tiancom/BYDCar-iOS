import SwiftUI

struct InjectView: View {

    let payload: Payload

    @EnvironmentObject private var engine: InjectionEngine
    @EnvironmentObject private var preferences: Preferences
    @EnvironmentObject private var library: PayloadLibrary
    @EnvironmentObject private var logs: LogStore

    @State private var channel: InjectionChannel = .usb
    @State private var hash: String?
    @State private var showsWhy = false
    @State private var isTestingBridge = false
    @State private var bridgeStatus: String?
    @State private var bridgeIsHealthy: Bool?
    @State private var alertInfo: AlertInfo?
    @State private var showsAlert = false

    private var canInject: Bool {
        channel == .bridge && preferences.bridgeURL != nil
    }

    init(payload: Payload) {
        self.payload = payload
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 16) {
                headerCard
                channelCard
                if channel == .usb {
                    usbNotice
                } else {
                    bridgeCard
                }
                stepsCard
                actionArea
                consoleCard
            }
            .padding(.horizontal, 20)
            .padding(.top, 8)
            .padding(.bottom, 40)
        }
        .screenBackground()
        .navigationTitle(payload.title)
        .navigationBarTitleDisplayMode(.inline)
        .task {
            if preferences.bridgeURL != nil {
                channel = .bridge
            }
            if !engine.isRunning {
                engine.reset()
            }
            hash = library.hash(for: payload)
        }
        .sheet(isPresented: $showsWhy) {
            USBExplanationSheet()
        }
        .alert(alertInfo?.title ?? "", isPresented: $showsAlert, presenting: alertInfo) { _ in
            Button("OK", role: .cancel) {}
        } message: { info in
            Text(info.message)
        }
    }

    // MARK: - Header

    private var headerCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 14) {
                Image(systemName: "memorychip")
                    .font(.system(size: 24, weight: .semibold))
                    .foregroundStyle(Palette.onAccent)
                    .frame(width: 54, height: 54)
                    .background(Circle().fill(Palette.onAccent.opacity(0.18)))

                VStack(alignment: .leading, spacing: 3) {
                    Text(payload.title)
                        .font(.system(size: 22, weight: .bold))
                        .foregroundStyle(Palette.onAccent)
                        .lineLimit(1)
                        .truncationMode(.middle)
                    Text(payload.subtitle)
                        .font(.system(size: 13))
                        .foregroundStyle(Palette.onAccent.opacity(0.8))
                }

                Spacer(minLength: 0)
            }

            VStack(alignment: .leading, spacing: 4) {
                Text("SHA-256")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(Palette.onAccent.opacity(0.65))
                Text(hash ?? "computing…")
                    .font(.system(size: 10.5, design: .monospaced))
                    .foregroundStyle(Palette.onAccent.opacity(0.9))
                    .lineLimit(2)
                    .truncationMode(.middle)
            }
        }
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: 22, style: .continuous)
                .fill(
                    LinearGradient(
                        colors: [Palette.accent, Palette.accent.opacity(0.75)],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
        )
    }

    // MARK: - Channel

    private var channelCard: some View {
        Card {
            VStack(alignment: .leading, spacing: 12) {
                CardTitle("Connection")
                Picker("Channel", selection: $channel) {
                    ForEach(InjectionChannel.allCases) { item in
                        Text(item.title).tag(item)
                    }
                }
                .pickerStyle(.segmented)

                Text(channel == .usb
                     ? "The Android build talks to the RCM device directly over USB."
                     : "A helper on your computer holds the USB link; the phone stays the payload library.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    private var usbNotice: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 8) {
                Image(systemName: "exclamationmark.triangle.fill")
                    .foregroundStyle(Palette.warning)
                Text("Unavailable on iPhone")
                    .font(.system(size: 15, weight: .semibold))
                Spacer()
                StatusPill(text: "Platform limit", color: Palette.warning)
            }

            Text("iOS gives third-party apps no host-side USB access, so the cable handshake used on Android cannot run here — with any certificate, signed or sideloaded.")
                .font(.footnote)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)

            HStack(spacing: 12) {
                Button("Why?") { showsWhy = true }
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(Palette.accent)
                    .buttonStyle(.plain)

                Spacer()

                Button("Use Wi-Fi bridge") { channel = .bridge }
                    .buttonStyle(TonalButtonStyle())
            }
        }
        .padding(16)
        .background(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .fill(Palette.warning.opacity(0.10))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .strokeBorder(Palette.warning.opacity(0.28), lineWidth: 1)
        )
    }

    private var bridgeCard: some View {
        Card {
            VStack(alignment: .leading, spacing: 10) {
                CardTitle("RCM bridge")
                TextField("http://192.168.1.20:8420", text: $preferences.bridgeURLString)
                    .keyboardType(.URL)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .font(.system(size: 15, design: .monospaced))
                    .padding(.horizontal, 12)
                    .padding(.vertical, 10)
                    .background(
                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                            .fill(Palette.cardMuted)
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                            .strokeBorder(Palette.outline, lineWidth: 1)
                    )

                HStack(spacing: 10) {
                    Button {
                        testBridge()
                    } label: {
                        if isTestingBridge {
                            ProgressView().controlSize(.small)
                        } else {
                            Text("Test connection")
                        }
                    }
                    .buttonStyle(TonalButtonStyle())
                    .disabled(isTestingBridge || preferences.bridgeURL == nil)

                    if let bridgeStatus {
                        Text(bridgeStatus)
                            .font(.footnote)
                            .foregroundStyle(bridgeIsHealthy == true ? Palette.success : Palette.danger)
                            .lineLimit(2)
                    }
                    Spacer(minLength: 0)
                }
            }
        }
    }

    // MARK: - Steps

    private var steps: [(String, String)] {
        switch channel {
        case .usb:
            return [
                ("Enter RCM", "Hold VOLUME + and press power once. The screen stays black."),
                ("Connect the cable", "A data cable plus a USB-C to USB-A adapter is recommended."),
                ("Inject", "Blocked by iOS — switch to the Wi-Fi bridge channel.")
            ]
        case .bridge:
            return [
                ("Enter RCM", "Hold VOLUME + and press power once. The screen stays black."),
                ("Connect to the helper", "Plug the console into the computer running bridge.py."),
                ("Inject", "Tap Inject payload — the bridge forwards the file over USB.")
            ]
        }
    }

    private var stepsCard: some View {
        Card {
            VStack(alignment: .leading, spacing: 14) {
                CardTitle("How it works")
                ForEach(Array(steps.enumerated()), id: \.offset) { index, step in
                    HStack(alignment: .top, spacing: 12) {
                        Text("\(index + 1)")
                            .font(.system(size: 12, weight: .bold))
                            .foregroundStyle(Palette.accent)
                            .frame(width: 24, height: 24)
                            .background(Circle().fill(Palette.accentContainer))

                        VStack(alignment: .leading, spacing: 3) {
                            Text(step.0)
                                .font(.system(size: 15, weight: .semibold))
                            Text(step.1)
                                .font(.footnote)
                                .foregroundStyle(.secondary)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        Spacer(minLength: 0)
                    }
                }
            }
        }
    }

    // MARK: - Action

    @ViewBuilder
    private var actionArea: some View {
        switch engine.state {
        case .idle:
            VStack(spacing: 8) {
                Button("Inject payload") { start() }
                    .buttonStyle(FilledButtonStyle())
                    .disabled(!canInject)
                    .opacity(canInject ? 1 : 0.45)

                if !canInject {
                    Text(channel == .usb
                         ? "Direct USB injection is not possible on iPhone."
                         : "Set the RCM bridge address above and test the connection.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
            }

        case .running(let stage, let progress):
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Text(stage)
                        .font(.system(size: 14, weight: .semibold))
                    Spacer()
                    Text("\(Int(progress * 100))%")
                        .font(.system(size: 13, weight: .medium, design: .monospaced))
                        .foregroundStyle(.secondary)
                }
                ProgressView(value: progress)
                    .tint(Palette.accent)
            }
            .padding(16)
            .background(
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .fill(Palette.card)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .strokeBorder(Palette.outline, lineWidth: 1)
            )

        case .succeeded:
            resultBanner(
                title: "Payload sent",
                message: "The bridge finished the handshake. The console should be booting now.",
                color: Palette.success,
                icon: "checkmark.circle.fill"
            )
            Button("Inject again") {
                engine.reset()
                start()
            }
            .buttonStyle(TonalButtonStyle(fullWidth: true))

        case .failed(let message):
            resultBanner(
                title: "Injection failed",
                message: message,
                color: Palette.danger,
                icon: "xmark.octagon.fill"
            )
            Button("Try again") {
                engine.reset()
                start()
            }
            .buttonStyle(TonalButtonStyle(fullWidth: true))
        }
    }

    private func resultBanner(title: String, message: String, color: Color, icon: String) -> some View {
        HStack(alignment: .top, spacing: 10) {
            Image(systemName: icon)
                .foregroundStyle(color)
                .font(.system(size: 18))
            VStack(alignment: .leading, spacing: 3) {
                Text(title)
                    .font(.system(size: 15, weight: .semibold))
                Text(message)
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 0)
        }
        .padding(16)
        .background(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .fill(color.opacity(0.10))
        )
    }

    // MARK: - Console

    private var consoleCard: some View {
        VStack(alignment: .leading, spacing: 7) {
            HStack {
                Text("CONSOLE")
                    .font(.system(size: 10.5, weight: .bold))
                    .tracking(1.2)
                    .foregroundStyle(Color.white.opacity(0.55))
                Spacer()
                Text("\(logs.entries.count) lines")
                    .font(.system(size: 10.5, design: .monospaced))
                    .foregroundStyle(Color.white.opacity(0.4))
            }

            let recent = Array(logs.entries.suffix(6))
            if recent.isEmpty {
                Text("—")
                    .font(.system(size: 11.5, design: .monospaced))
                    .foregroundStyle(Color.white.opacity(0.5))
            } else {
                ForEach(recent) { entry in
                    Text("\(entry.date.formatted(date: .omitted, time: .standard))  \(entry.message)")
                        .font(.system(size: 11.5, design: .monospaced))
                        .foregroundStyle(entry.level == .error ? Color(hex: 0xFF9A90) : Color(hex: 0x9FD6F5))
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
            }
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .fill(Palette.console)
        )
    }

    // MARK: - Actions

    private func start() {
        Task {
            await engine.inject(
                payload: payload,
                channel: channel,
                bridgeURL: preferences.bridgeURL,
                token: preferences.bridgeToken
            )
        }
    }

    private func testBridge() {
        guard let url = preferences.bridgeURL else {
            alertInfo = AlertInfo(title: "Error occurred", message: "The bridge address is not a valid URL.")
            showsAlert = true
            return
        }
        isTestingBridge = true
        bridgeStatus = nil
        Task {
            do {
                let info = try await BridgeClient(baseURL: url, token: preferences.bridgeToken).ping()
                isTestingBridge = false
                bridgeIsHealthy = info.ok
                bridgeStatus = info.ok ? "Online · \(info.platform ?? "unknown")" : "Rejected"
                logs.info("Bridge check: \(bridgeStatus ?? "")")
            } catch {
                isTestingBridge = false
                bridgeIsHealthy = false
                bridgeStatus = error.localizedDescription
                logs.error("Bridge check failed: \(error.localizedDescription)")
            }
        }
    }
}

// MARK: - Explanation sheet

struct USBExplanationSheet: View {

    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    Text("Why the cable doesn't work on iOS")
                        .font(.system(size: 22, weight: .bold))

                    Text(InjectionEngine.usb.explanation)
                        .font(.system(size: 15))
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)

                    Card {
                        VStack(alignment: .leading, spacing: 10) {
                            Text("What still works on iPhone")
                                .font(.system(size: 15, weight: .semibold))
                            bullet("Payload library with import, download, hashing and updates.")
                            bullet("Serial number checker with barcode scanning.")
                            bullet("Light, dark and system appearance.")
                            bullet("Wi-Fi bridge: the phone sends the .bin to a helper wired to the console.")
                        }
                    }
                }
                .padding(20)
            }
            .screenBackground()
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Close") { dismiss() }
                }
            }
        }
    }

    private func bullet(_ text: String) -> some View {
        HStack(alignment: .top, spacing: 8) {
            Text("•").foregroundStyle(Palette.accent)
            Text(text)
                .font(.footnote)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}
