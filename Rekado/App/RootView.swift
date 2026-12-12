import SwiftUI

enum RootSheet: String, Identifiable {
    case settings
    case about

    var id: String { rawValue }
}

// MARK: - Shared chrome

/// Large title + overflow menu, identical on every tab (the Android build puts
/// Settings / About / Donate behind the same overflow).
struct RekadoNavigation: ViewModifier {

    let title: String

    @State private var sheet: RootSheet?

    func body(content: Content) -> some View {
        content
            .navigationTitle(title)
            .navigationBarTitleDisplayMode(.large)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Menu {
                        Button {
                            sheet = .settings
                        } label: {
                            Label("Settings", systemImage: "gearshape")
                        }

                        Button {
                            sheet = .about
                        } label: {
                            Label("About Rekado", systemImage: "info.circle")
                        }

                        Divider()

                        if let url = URL(string: Links.payPal) {
                            Link(destination: url) {
                                Label("Support development", systemImage: "heart")
                            }
                        }
                    } label: {
                        Image(systemName: "ellipsis.circle")
                            .font(.system(size: 17, weight: .semibold))
                    }
                    .accessibilityLabel("More options")
                }
            }
            .sheet(item: $sheet) { sheet in
                switch sheet {
                case .settings:
                    NavigationStack {
                        SettingsView()
                            .toolbar {
                                ToolbarItem(placement: .confirmationAction) {
                                    Button("Done") { self.sheet = nil }
                                }
                            }
                    }
                case .about:
                    NavigationStack {
                        AboutView()
                            .toolbar {
                                ToolbarItem(placement: .confirmationAction) {
                                    Button("Done") { self.sheet = nil }
                                }
                            }
                    }
                }
            }
    }
}

extension View {

    func rekadoNavigation(_ title: String) -> some View {
        modifier(RekadoNavigation(title: title))
    }
}

// MARK: - Root

struct RootView: View {

    @EnvironmentObject private var preferences: Preferences
    @EnvironmentObject private var logs: LogStore
    @EnvironmentObject private var library: PayloadLibrary
    @EnvironmentObject private var engine: InjectionEngine

    @State private var didRunAutoInjector = false

    var body: some View {
        TabView {
            NavigationStack {
                PayloadsView()
                    .rekadoNavigation("Payloads")
            }
            .tabItem { Label("Payloads", systemImage: "shippingbox") }

            NavigationStack {
                ToolsView()
                    .rekadoNavigation("Tools")
            }
            .tabItem { Label("Tools", systemImage: "wrench.and.screwdriver") }

            NavigationStack {
                GuideView()
                    .rekadoNavigation("Instructions")
            }
            .tabItem { Label("Instructions", systemImage: "book") }

            NavigationStack {
                LogsView()
                    .rekadoNavigation("Logs")
            }
            .tabItem { Label("Logs", systemImage: "text.alignleft") }
        }
        .task {
            await runAutoInjectorIfNeeded()
        }
    }

    /// The Android auto-injector fires when the console is plugged in. iOS cannot
    /// observe USB attach events, so app launch becomes the trigger.
    private func runAutoInjectorIfNeeded() async {
        guard !didRunAutoInjector else { return }
        didRunAutoInjector = true
        guard preferences.autoInjectorEnabled, let bridgeURL = preferences.bridgeURL else { return }

        let fileName = preferences.autoInjectorPayload ?? library.payloads.first?.fileName
        guard let fileName, let payload = library.payload(named: fileName) else {
            logs.error("Auto-injector: selected payload is missing.")
            return
        }
        logs.info("Auto-injector enabled: injecting \(payload.fileName)")
        await engine.inject(payload: payload, channel: .bridge, bridgeURL: bridgeURL, token: preferences.bridgeToken)
    }
}
