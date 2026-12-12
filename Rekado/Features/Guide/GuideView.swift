import SwiftUI

struct GuideView: View {

    var body: some View {
        ScrollView {
            VStack(spacing: 16) {
                stepCard(
                    index: 1,
                    title: "Cable",
                    text: """
                    First, you need to find a cable to connect your device to the Nintendo Switch. For proper work, this should be a cable that is designed for data transmission, not just for charging.

                    For the bridge setup an A-to-C cable plus a USB-C to USB-A adapter is recommended.
                    """
                )

                stepCard(
                    index: 2,
                    title: "Payload",
                    text: """
                    Add your payload from the device's memory (tap the "+" button), download it via a direct link (the button with the arrow icon) on the "Payloads" screen, or keep a copy inside the app folder, which is visible in the Files app under "On My iPhone › Rekado › Payloads".

                    You can also use one of the bundled payloads — Fusee & Hekate.
                    """
                )

                rcmCard

                stepCard(
                    index: 4,
                    title: "Final",
                    text: """
                    Connect the console to the computer running the RCM bridge, enter RCM, then pick a payload in Rekado and tap "Inject payload". The bridge reports every step in the console panel.
                    """
                )

                noticeCard
            }
            .padding(.horizontal, 20)
            .padding(.top, 8)
            .padding(.bottom, 40)
        }
        .screenBackground()
    }

    private func stepCard(index: Int, title: String, text: String) -> some View {
        Card {
            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 10) {
                    Text("\(index)")
                        .font(.system(size: 12, weight: .bold))
                        .foregroundStyle(Palette.onAccent)
                        .frame(width: 22, height: 22)
                        .background(Circle().fill(Palette.accent))
                    CardTitle(title)
                }
                Text(text)
                    .font(.system(size: 14.5))
                    .foregroundStyle(.secondary)
                    .lineSpacing(3)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    private var rcmCard: some View {
        Card {
            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 10) {
                    Text("3")
                        .font(.system(size: 12, weight: .bold))
                        .foregroundStyle(Palette.onAccent)
                        .frame(width: 22, height: 22)
                        .background(Circle().fill(Palette.accent))
                    CardTitle("RCM")
                    Spacer()
                    if let url = URL(string: Links.rcmHelp) {
                        Link(destination: url) {
                            Image(systemName: "info.circle")
                                .font(.system(size: 17, weight: .medium))
                                .foregroundStyle(Palette.accent)
                        }
                        .accessibilityLabel("Help")
                    }
                }
                Text("""
                Enter your Nintendo Switch into RCM mode in any convenient way.

                Your Nintendo Switch will power on by itself when plugged in, be sure to hold "VOLUME +".
                """)
                .font(.system(size: 14.5))
                .foregroundStyle(.secondary)
                .lineSpacing(3)
                .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    private var noticeCard: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 8) {
                Image(systemName: "iphone.gen3.radiowaves.left.and.right")
                    .foregroundStyle(Palette.accent)
                Text("About the iOS build")
                    .font(.system(size: 15, weight: .semibold))
            }
            Text("""
            Android talks to the RCM device over USB directly. iOS exposes no host-side USB API to apps, so the cable step has to run on a helper host (a computer or a Raspberry Pi) through the built-in Wi-Fi bridge. Everything else — payload library, updates, serial checker, logs — lives on the phone.
            """)
            .font(.footnote)
            .foregroundStyle(.secondary)
            .fixedSize(horizontal: false, vertical: true)
        }
        .padding(16)
        .background(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .fill(Palette.accentContainer.opacity(0.6))
        )
    }
}
