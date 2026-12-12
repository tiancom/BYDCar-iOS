import SwiftUI
import UniformTypeIdentifiers

struct PayloadsView: View {

    @EnvironmentObject private var library: PayloadLibrary
    @EnvironmentObject private var preferences: Preferences

    @State private var showsImporter = false
    @State private var showsDownload = false
    @State private var selectedPayload: Payload?
    @State private var toastMessage: String?
    @State private var alertInfo: AlertInfo?
    @State private var showsAlert = false
    @State private var isCheckingUpdates = false

    private var visiblePayloads: [Payload] {
        preferences.hideBundledPayloads ? library.payloads.filter { !$0.isBundled } : library.payloads
    }

    private var binType: UTType {
        UTType(filenameExtension: "bin") ?? .data
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 16) {
                payloadsCard
                updatesCard
                Text("Tap a payload to inject it. Built-in payloads are updated from pavlorekun.dev; your own files live in the app folder and are visible in the Files app.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, 4)
            }
            .padding(.horizontal, 20)
            .padding(.top, 8)
            .padding(.bottom, 120)
        }
        .screenBackground()
        .overlay(alignment: .bottomTrailing) { floatingButtons }
        .navigationDestination(item: $selectedPayload) { payload in
            InjectView(payload: payload)
        }
        .fileImporter(
            isPresented: $showsImporter,
            allowedContentTypes: [binType],
            allowsMultipleSelection: false,
            onCompletion: handleImport
        )
        .sheet(isPresented: $showsDownload) {
            DownloadPayloadSheet { payload in
                toastMessage = "Payload \(payload.fileName) downloaded successfully!"
            }
        }
        .toast($toastMessage)
        .alert(alertInfo?.title ?? "", isPresented: $showsAlert, presenting: alertInfo) { info in
            if let confirmTitle = info.confirmTitle {
                Button(confirmTitle) { info.confirm?() }
                Button("Cancel", role: .cancel) {}
            } else {
                Button("OK", role: .cancel) {}
            }
        } message: { info in
            Text(info.message)
        }
    }

    // MARK: - Sections

    private var payloadsCard: some View {
        Card {
            VStack(alignment: .leading, spacing: 4) {
                HStack {
                    CardTitle("Payloads")
                    Spacer()
                    if !library.payloads.isEmpty {
                        Text("\(visiblePayloads.count)")
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundStyle(.secondary)
                    }
                }
                .padding(.bottom, 6)

                if visiblePayloads.isEmpty {
                    emptyState
                } else {
                    ForEach(Array(visiblePayloads.enumerated()), id: \.offset) { index, payload in
                        if index > 0 {
                            Hairline().padding(.vertical, 2)
                        }
                        payloadRow(payload)
                    }
                }
            }
        }
    }

    private var emptyState: some View {
        VStack(spacing: 8) {
            Image(systemName: "tray")
                .font(.system(size: 26, weight: .regular))
                .foregroundStyle(.secondary)
            Text("No payloads")
                .font(.system(size: 16, weight: .semibold))
            Text(preferences.hideBundledPayloads
                 ? "Bundled payloads are hidden. Add your own payload or turn hiding off in Settings."
                 : "Add a .bin payload from the Files app.")
                .font(.footnote)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 18)
    }

    private func payloadRow(_ payload: Payload) -> some View {
        HStack(spacing: 10) {
            Button {
                selectedPayload = payload
            } label: {
                HStack(spacing: 12) {
                    RoundedRectangle(cornerRadius: 11, style: .continuous)
                        .fill(Palette.accentContainer)
                        .frame(width: 38, height: 38)
                        .overlay(
                            Image(systemName: payload.isBundled ? "memorychip" : "doc.fill")
                                .font(.system(size: 16, weight: .semibold))
                                .foregroundStyle(Palette.accent)
                        )

                    VStack(alignment: .leading, spacing: 2) {
                        Text(payload.title)
                            .font(.system(size: 16, weight: .medium))
                            .foregroundStyle(.primary)
                            .lineLimit(1)
                            .truncationMode(.middle)
                        Text(payload.subtitle)
                            .font(.system(size: 12.5))
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                    }

                    Spacer(minLength: 4)

                    Image(systemName: "chevron.right")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(.tertiary)
                }
                .padding(.vertical, 9)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)

            if !payload.isBundled {
                Button {
                    library.delete(payload)
                    toastMessage = "Removed payload: \(payload.fileName)"
                } label: {
                    Image(systemName: "trash")
                        .font(.system(size: 15, weight: .medium))
                        .foregroundStyle(Palette.danger)
                        .frame(width: 34, height: 34)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Remove payload")
            }
        }
    }

    private var updatesCard: some View {
        Card {
            VStack(alignment: .leading, spacing: 10) {
                CardTitle("Update bundled payloads")
                Text("Check for updates for all built-in payloads — Fusee & Hekate.")
                    .font(.system(size: 14))
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)

                HStack {
                    Spacer()
                    if isCheckingUpdates {
                        ProgressView()
                            .controlSize(.small)
                            .padding(.trailing, 6)
                    }
                    Button("Check for updates") {
                        checkUpdates()
                    }
                    .buttonStyle(TonalButtonStyle())
                    .disabled(isCheckingUpdates)
                }
            }
        }
    }

    private var floatingButtons: some View {
        VStack(spacing: 12) {
            FloatingActionButton(systemImage: "arrow.down", label: "Download payload", prominent: false) {
                showsDownload = true
            }
            FloatingActionButton(systemImage: "plus", label: "Add own payload") {
                showsImporter = true
            }
        }
        .padding(.trailing, 20)
        .padding(.bottom, 20)
    }

    // MARK: - Actions

    private func handleImport(_ result: Result<[URL], Error>) {
        switch result {
        case .success(let urls):
            guard let url = urls.first else { return }
            do {
                let payload = try library.importPayload(from: url)
                toastMessage = "Added new payload: \(payload.fileName)"
            } catch {
                present(AlertInfo(title: "Error occurred", message: error.localizedDescription))
            }
        case .failure(let error):
            present(AlertInfo(title: "Error occurred", message: error.localizedDescription))
        }
    }

    private func checkUpdates() {
        guard !isCheckingUpdates else { return }
        isCheckingUpdates = true
        Task {
            let result = await library.checkForUpdates()
            isCheckingUpdates = false
            switch result {
            case .upToDate:
                present(AlertInfo(
                    title: "No updates",
                    message: "No updates were found. You are using the latest built-in payloads."
                ))
            case .available(let entries):
                let names = entries.map(\.title).joined(separator: ", ")
                present(AlertInfo(
                    title: "Payloads updates",
                    message: "There is an update for some bundled payloads (\(names)). The update is recommended.",
                    confirmTitle: "Update payloads",
                    confirm: {
                        Task {
                            let updated = await library.applyUpdates(entries)
                            toastMessage = updated.isEmpty
                                ? "No updates were found. You are using the latest built-in payloads."
                                : "Updated: \(updated.joined(separator: ", "))"
                        }
                    }
                ))
            case .failed(let reason):
                present(AlertInfo(
                    title: "Error occurred",
                    message: "An unexpected error has occurred. Please try again later.\n\n\(reason)"
                ))
            }
        }
    }

    private func present(_ info: AlertInfo) {
        alertInfo = info
        showsAlert = true
    }
}
