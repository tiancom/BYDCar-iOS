import SwiftUI

struct AboutView: View {

    var body: some View {
        ScrollView {
            VStack(spacing: 0) {
                Image("RekadoLogo")
                    .resizable()
                    .scaledToFit()
                    .frame(width: 84, height: 84)
                    .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
                    .padding(.top, 24)

                Text("Rekado")
                    .font(.system(size: 22, weight: .semibold))
                    .padding(.top, 14)

                Text("Version \(SettingsView.versionString)")
                    .font(.system(size: 13))
                    .foregroundStyle(.secondary)
                    .padding(.top, 3)

                if let url = URL(string: Links.gitHubProject) {
                    Link("github.com/MenosGrante/Rekado", destination: url)
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(Palette.accent)
                        .padding(.top, 8)
                }

                Card {
                    VStack(alignment: .leading, spacing: 8) {
                        CardTitle("Description")
                        Text("Rekado is a toolkit app for your Nintendo Switch that includes payloads injection and checking consoles for vulnerability by serial number.")
                            .font(.system(size: 14.5))
                            .foregroundStyle(.secondary)
                            .lineSpacing(2)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                .padding(.top, 20)

                Card(padding: 0) {
                    VStack(spacing: 0) {
                        CardTitle("Developer")
                            .padding(.horizontal, 18)
                            .padding(.top, 18)
                            .padding(.bottom, 10)

                        developerRow(
                            icon: "globe",
                            title: "Portfolio",
                            summary: "All information about the developer and the blog with news",
                            url: Links.personalSite
                        )
                        Hairline().padding(.horizontal, 18)
                        developerRow(
                            icon: "camera",
                            title: "Instagram",
                            summary: "Personal page",
                            url: Links.instagram
                        )
                        Hairline().padding(.horizontal, 18)
                        developerRow(
                            icon: "chevron.left.forwardslash.chevron.right",
                            title: "GitHub",
                            summary: "List of the open-source apps",
                            url: Links.gitHub
                        )
                        Hairline().padding(.horizontal, 18)
                        developerRow(
                            icon: "at",
                            title: "X (Twitter)",
                            summary: "Personal micro-blog",
                            url: Links.x
                        )
                    }
                    .padding(.bottom, 8)
                }
                .padding(.top, 16)

                if let url = URL(string: Links.payPal) {
                    Link(destination: url) {
                        HStack(spacing: 8) {
                            Image(systemName: "heart.fill")
                            Text("Support on \"PayPal\"")
                        }
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(Palette.onAccent)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 14)
                        .background(
                            RoundedRectangle(cornerRadius: 16, style: .continuous)
                                .fill(Palette.accent)
                        )
                    }
                    .padding(.top, 16)
                }

                Text("I have created and am supporting this and my other apps in my free time. If you would like to support me, you can donate via PayPal to help support me and my projects.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                    .padding(.top, 12)
                    .padding(.horizontal, 8)
            }
            .padding(.horizontal, 20)
            .padding(.bottom, 40)
        }
        .screenBackground()
        .navigationTitle("About Rekado")
        .navigationBarTitleDisplayMode(.inline)
    }

    private func developerRow(icon: String, title: String, summary: String, url: String) -> some View {
        Group {
            if let link = URL(string: url) {
                Link(destination: link) {
                    rowContent(icon: icon, title: title, summary: summary)
                }
            } else {
                rowContent(icon: icon, title: title, summary: summary)
            }
        }
        .buttonStyle(.plain)
    }

    private func rowContent(icon: String, title: String, summary: String) -> some View {
        HStack(spacing: 14) {
            Image(systemName: icon)
                .font(.system(size: 17, weight: .medium))
                .foregroundStyle(Palette.accent)
                .frame(width: 26)

            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.system(size: 15, weight: .medium))
                    .foregroundStyle(.primary)
                Text(summary)
                    .font(.system(size: 12.5))
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 0)
            Image(systemName: "arrow.up.right")
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(.tertiary)
        }
        .padding(.horizontal, 18)
        .padding(.vertical, 12)
    }
}
