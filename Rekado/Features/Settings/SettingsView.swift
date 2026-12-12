import SwiftUI

struct SettingsView: View {

    @EnvironmentObject private var preferences: Preferences
    @EnvironmentObject private var library: PayloadLibrary

    @State private var showsClearConfirmation = false

    private var payloadBinding: Binding<String> {
        Binding(
            get: { preferences.autoInjectorPayload ?? library.payloads.first?.fileName ?? "" },
            set: { preferences.autoInjectorPayload = $0.isEmpty ? nil : $0 }
        )
    }

    var body: some View {
        Form {
            Section {
                Picker("Theme", selection: $preferences.theme) {
                    ForEach(AppTheme.allCases) { theme in
                        Text(theme.title).tag(theme)
                    }
                }
                Text("Main theme of the app. \"System default\" follows the iPhone appearance setting, which is what makes the app switch between light and dark automatically.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            } header: {
                Text("Appearance")
            }

            Section {
                Toggle("Auto-injector", isOn: $preferences.autoInjectorEnabled)
                Picker("Payload", selection: payloadBinding) {
                    if library.payloads.isEmpty {
                        Text("Not set").tag("")
                    }
                    ForEach(library.payloads) { payload in
                        Text(payload.fileName).tag(payload.fileName)
                    }
                }
                .disabled(!preferences.autoInjectorEnabled || library.payloads.isEmpty)

                Text("Automatic injection of payloads without your confirmation using the selected payload. iOS cannot observe USB attach events, so the trigger is app launch and it requires the Wi-Fi bridge.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            } header: {
                Text("Auto-injector")
            }

            Section {
                Toggle("Hide bundled payloads", isOn: $preferences.hideBundledPayloads)
                Button("Clear", role: .destructive) {
                    showsClearConfirmation = true
                }
                Text("Removes all added payloads except the bundled ones (Fusee & Hekate).")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            } header: {
                Text("Payloads")
            }

            Section {
                TextField("http://192.168.1.20:8420", text: $preferences.bridgeURLString)
                    .keyboardType(.URL)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .font(.system(size: 15, design: .monospaced))

                SecureField("Access token (optional)", text: $preferences.bridgeToken)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()

                Text("The helper agent in tools/rcm-bridge holds the USB link to the console. Point the app at its address to enable injection.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            } header: {
                Text("RCM bridge")
            }

            Section {
                HStack {
                    Text("Version")
                    Spacer()
                    Text(Self.versionString)
                        .foregroundStyle(.secondary)
                }
                HStack {
                    Text("Payloads folder")
                    Spacer()
                    Text("\(library.payloads.count) files")
                        .foregroundStyle(.secondary)
                }
            } footer: {
                Text("Rekado for iOS · port of the Android app by Pavlo Rekun.")
            }
        }
        .navigationTitle("Settings")
        .scrollContentBackground(.hidden)
        .screenBackground()
        .confirmationDialog(
            "Clear payloads?",
            isPresented: $showsClearConfirmation,
            titleVisibility: .visible
        ) {
            Button("Clear", role: .destructive) {
                library.deleteExternalPayloads()
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("Are you sure you want to delete payloads?")
        }
    }

    static var versionString: String {
        let short = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "1.0"
        let build = Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? "1"
        return "\(short) (\(build))"
    }
}
