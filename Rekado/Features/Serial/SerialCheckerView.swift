import AVFoundation
import SwiftUI

struct SerialCheckerView: View {

    @State private var serial = ""
    @State private var verdict: ConsoleVerdict?
    @State private var problem: String?
    @State private var showsScanner = false
    @State private var permissionProblem: String?

    var body: some View {
        ScrollView {
            VStack(spacing: 16) {
                checkerCard
                informationCard
            }
            .padding(.horizontal, 20)
            .padding(.top, 8)
            .padding(.bottom, 40)
        }
        .screenBackground()
        .navigationTitle("Serial checker")
        .navigationBarTitleDisplayMode(.inline)
        .sheet(isPresented: $showsScanner) {
            NavigationStack {
                BarcodeScannerView { code in
                    showsScanner = false
                    serial = String(code.prefix(SerialNumberChecker.maximumLength)).uppercased()
                    check()
                }
                .ignoresSafeArea(edges: .bottom)
                .navigationTitle("Scan barcode")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        Button("Cancel") { showsScanner = false }
                    }
                }
            }
        }
        .alert("Camera unavailable", isPresented: Binding(
            get: { permissionProblem != nil },
            set: { if !$0 { permissionProblem = nil } }
        )) {
            Button("OK", role: .cancel) { permissionProblem = nil }
        } message: {
            Text(permissionProblem ?? "")
        }
    }

    // MARK: - Checker

    private var checkerCard: some View {
        Card {
            VStack(alignment: .leading, spacing: 12) {
                CardTitle("Checker")

                HStack(spacing: 10) {
                    TextField("Serial number", text: $serial)
                        .textInputAutocapitalization(.characters)
                        .autocorrectionDisabled()
                        .font(.system(size: 16, design: .monospaced))
                        .padding(.horizontal, 12)
                        .padding(.vertical, 11)
                        .background(
                            RoundedRectangle(cornerRadius: 12, style: .continuous)
                                .fill(Palette.cardMuted)
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: 12, style: .continuous)
                                .strokeBorder(Palette.outline, lineWidth: 1)
                        )
                        .onChange(of: serial) { _, newValue in
                            if newValue.count > SerialNumberChecker.maximumLength {
                                serial = String(newValue.prefix(SerialNumberChecker.maximumLength))
                            }
                            verdict = nil
                            problem = nil
                        }

                    Button {
                        startScanning()
                    } label: {
                        Image(systemName: "barcode.viewfinder")
                            .font(.system(size: 20, weight: .medium))
                            .foregroundStyle(Palette.accent)
                            .frame(width: 44, height: 44)
                            .background(
                                RoundedRectangle(cornerRadius: 12, style: .continuous)
                                    .fill(Palette.accentContainer)
                            )
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Scan barcode")
                }

                HStack {
                    Text("\(serial.count)/\(SerialNumberChecker.maximumLength)")
                        .font(.system(size: 12, design: .monospaced))
                        .foregroundStyle(.secondary)
                    Spacer()
                    Button("Check") { check() }
                        .buttonStyle(TonalButtonStyle())
                }

                if let verdict {
                    resultRow(verdict)
                } else if let problem {
                    HStack(spacing: 8) {
                        Image(systemName: "xmark.circle.fill")
                            .foregroundStyle(Palette.danger)
                        Text(problem)
                            .font(.footnote)
                            .foregroundStyle(Palette.danger)
                    }
                }
            }
        }
    }

    private func resultRow(_ verdict: ConsoleVerdict) -> some View {
        HStack(spacing: 10) {
            Circle()
                .fill(color(for: verdict))
                .frame(width: 9, height: 9)
            Text(verdict.title)
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(color(for: verdict))
            Spacer()
        }
        .padding(12)
        .background(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .fill(color(for: verdict).opacity(0.12))
        )
        .transition(.opacity)
    }

    // MARK: - Information

    private var informationCard: some View {
        Card {
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    CardTitle("Information")
                    Spacer()
                    if let url = URL(string: Links.serialCheckerHelp) {
                        Link(destination: url) {
                            Image(systemName: "info.circle")
                                .font(.system(size: 17, weight: .medium))
                                .foregroundStyle(Palette.accent)
                        }
                        .accessibilityLabel("Help")
                    }
                }

                ForEach(SerialNumberChecker.ranges, id: \.prefix) { range in
                    VStack(alignment: .leading, spacing: 4) {
                        Text(range.prefix)
                            .font(.system(size: 13.5, weight: .semibold))
                        if let notPatched = range.notPatched {
                            infoLine("Not patched", notPatched, color: Palette.success)
                        }
                        if let possibly = range.possiblyPatched {
                            infoLine("Possibly patched", possibly, color: Palette.warning)
                        }
                        if let patched = range.patched {
                            infoLine("Patched", patched, color: Palette.danger)
                        }
                        if let note = range.note {
                            Text(note)
                                .font(.system(size: 12))
                                .foregroundStyle(.secondary)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }
                    .padding(.bottom, 2)
                }
            }
        }
    }

    private func infoLine(_ label: String, _ value: String, color: Color) -> some View {
        HStack(alignment: .top, spacing: 6) {
            Text(label)
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(color)
                .frame(width: 104, alignment: .leading)
            Text(value)
                .font(.system(size: 12, design: .monospaced))
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
        }
    }

    private func color(for verdict: ConsoleVerdict) -> Color {
        switch verdict {
        case .notPatched: return Palette.success
        case .possiblyPatched: return Palette.warning
        case .patched, .error: return Palette.danger
        }
    }

    // MARK: - Actions

    private func check() {
        switch SerialNumberChecker.check(serial) {
        case .success(let result):
            withAnimation(.easeInOut(duration: 0.2)) {
                verdict = result
                problem = nil
            }
        case .failure(let failure):
            withAnimation(.easeInOut(duration: 0.2)) {
                verdict = nil
                problem = failure.errorDescription
            }
        }
    }

    private func startScanning() {
        switch AVCaptureDevice.authorizationStatus(for: .video) {
        case .authorized:
            showsScanner = true
        case .notDetermined:
            AVCaptureDevice.requestAccess(for: .video) { granted in
                DispatchQueue.main.async {
                    if granted {
                        showsScanner = true
                    } else {
                        permissionProblem = "Camera access is required to scan the serial number barcode. Enable it in Settings › Rekado › Camera."
                    }
                }
            }
        default:
            permissionProblem = "Camera access is required to scan the serial number barcode. Enable it in Settings › Rekado › Camera."
        }
    }
}
