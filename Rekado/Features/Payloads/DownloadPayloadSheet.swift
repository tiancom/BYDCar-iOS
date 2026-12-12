import SwiftUI

struct DownloadPayloadSheet: View {

    @EnvironmentObject private var library: PayloadLibrary
    @Environment(\.dismiss) private var dismiss

    var onDownloaded: (Payload) -> Void

    @State private var name = ""
    @State private var urlString = ""
    @State private var isDownloading = false
    @State private var errorMessage: String?

    init(onDownloaded: @escaping (Payload) -> Void) {
        self.onDownloaded = onDownloaded
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("Name", text: $name)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                    TextField("URL", text: $urlString)
                        .keyboardType(.URL)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                } footer: {
                    Text("The file is stored as <name>.bin inside the app's Payloads folder.")
                }

                if let errorMessage {
                    Section {
                        Label(errorMessage, systemImage: "exclamationmark.triangle.fill")
                            .font(.footnote)
                            .foregroundStyle(Palette.danger)
                    }
                }

                Section {
                    Button {
                        download()
                    } label: {
                        HStack {
                            Spacer()
                            if isDownloading {
                                ProgressView().padding(.trailing, 6)
                            }
                            Text(isDownloading ? "Downloading…" : "Download")
                                .font(.system(size: 16, weight: .semibold))
                            Spacer()
                        }
                    }
                    .disabled(isDownloading)
                }
            }
            .navigationTitle("Download")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
            }
        }
        .presentationDetents([.medium, .large])
    }

    private func download() {
        errorMessage = nil
        isDownloading = true
        Task {
            do {
                let payload = try await library.download(name: name, urlString: urlString)
                isDownloading = false
                onDownloaded(payload)
                dismiss()
            } catch {
                isDownloading = false
                errorMessage = error.localizedDescription
            }
        }
    }
}
