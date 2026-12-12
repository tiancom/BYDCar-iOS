import SwiftUI
import UIKit

// MARK: - Palette

/// Colours are taken from the Android app's Material 3 scheme so both builds
/// look like the same product, and every token adapts to light / dark mode.
extension UIColor {

    convenience init(hex: UInt32) {
        self.init(
            red: CGFloat((hex >> 16) & 0xFF) / 255,
            green: CGFloat((hex >> 8) & 0xFF) / 255,
            blue: CGFloat(hex & 0xFF) / 255,
            alpha: 1
        )
    }
}

extension Color {

    init(hex: UInt32) {
        self.init(uiColor: UIColor(hex: hex))
    }

    static func adaptive(light: UInt32, dark: UInt32) -> Color {
        Color(uiColor: UIColor { traits in
            traits.userInterfaceStyle == .dark ? UIColor(hex: dark) : UIColor(hex: light)
        })
    }
}

enum Palette {
    static let accent = Color.adaptive(light: 0x006494, dark: 0x8BCEFF)
    static let accentContainer = Color.adaptive(light: 0xD6ECFB, dark: 0x0C3A55)
    static let onAccent = Color.adaptive(light: 0xFFFFFF, dark: 0x00243A)
    static let background = Color.adaptive(light: 0xFFFBFF, dark: 0x1B1B1F)
    static let card = Color.adaptive(light: 0xFFFFFF, dark: 0x232328)
    static let cardMuted = Color.adaptive(light: 0xF3F0F6, dark: 0x2B2B31)
    static let outline = Color.adaptive(light: 0xE3DFE7, dark: 0x393940)
    static let success = Color.adaptive(light: 0x1B7F3B, dark: 0x7EDBA2)
    static let warning = Color.adaptive(light: 0x9A5B00, dark: 0xFFC46B)
    static let danger = Color.adaptive(light: 0xB3261E, dark: 0xFFB4AB)
    static let console = Color.adaptive(light: 0x14161A, dark: 0x0E0F12)
}

// MARK: - Building blocks

struct Card<Content: View>: View {

    private let padding: CGFloat
    private let content: Content

    init(padding: CGFloat = 18, @ViewBuilder content: () -> Content) {
        self.padding = padding
        self.content = content()
    }

    var body: some View {
        content
            .padding(padding)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                RoundedRectangle(cornerRadius: 20, style: .continuous)
                    .fill(Palette.card)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 20, style: .continuous)
                    .strokeBorder(Palette.outline, lineWidth: 1)
            )
    }
}

struct CardTitle: View {

    let text: String

    init(_ text: String) {
        self.text = text
    }

    var body: some View {
        Text(text)
            .font(.system(size: 19, weight: .semibold))
            .foregroundStyle(.primary)
    }
}

struct StatusPill: View {

    let text: String
    let color: Color

    var body: some View {
        Text(text)
            .font(.system(size: 12, weight: .semibold))
            .padding(.horizontal, 10)
            .padding(.vertical, 5)
            .foregroundStyle(color)
            .background(Capsule().fill(color.opacity(0.16)))
    }
}

struct FloatingActionButton: View {

    let systemImage: String
    let label: String
    var prominent: Bool = true
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: systemImage)
                .font(.system(size: 20, weight: .semibold))
                .foregroundStyle(prominent ? Palette.onAccent : Palette.accent)
                .frame(width: 56, height: 56)
                .background(Circle().fill(prominent ? Palette.accent : Palette.accentContainer))
                .shadow(color: Color.black.opacity(0.18), radius: 10, x: 0, y: 6)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
    }
}

struct TonalButtonStyle: ButtonStyle {

    var fullWidth = false

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 15, weight: .semibold))
            .foregroundStyle(Palette.accent)
            .padding(.horizontal, 18)
            .padding(.vertical, 11)
            .frame(maxWidth: fullWidth ? .infinity : nil)
            .background(
                Capsule().fill(Palette.accentContainer.opacity(configuration.isPressed ? 0.7 : 1))
            )
    }
}

struct FilledButtonStyle: ButtonStyle {

    var tint: Color = Palette.accent

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 16, weight: .semibold))
            .foregroundStyle(Palette.onAccent)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 15)
            .background(
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .fill(tint.opacity(configuration.isPressed ? 0.82 : 1))
            )
    }
}

struct Hairline: View {

    var body: some View {
        Rectangle()
            .fill(Palette.outline)
            .frame(height: 1)
    }
}

// MARK: - Alerts

struct AlertInfo: Identifiable {
    let id = UUID()
    var title: String
    var message: String
    var confirmTitle: String?
    var confirm: (() -> Void)?

    init(title: String, message: String, confirmTitle: String? = nil, confirm: (() -> Void)? = nil) {
        self.title = title
        self.message = message
        self.confirmTitle = confirmTitle
        self.confirm = confirm
    }
}

// MARK: - Toast

struct ToastModifier: ViewModifier {

    @Binding var message: String?

    func body(content: Content) -> some View {
        content
            .overlay(alignment: .bottom) {
                if let message {
                    Text(message)
                        .font(.footnote.weight(.medium))
                        .multilineTextAlignment(.center)
                        .foregroundStyle(.primary)
                        .padding(.horizontal, 16)
                        .padding(.vertical, 11)
                        .background(Capsule().fill(Palette.cardMuted))
                        .overlay(Capsule().strokeBorder(Palette.outline, lineWidth: 1))
                        .padding(.horizontal, 24)
                        .padding(.bottom, 28)
                        .transition(.move(edge: .bottom).combined(with: .opacity))
                        .task(id: message) {
                            try? await Task.sleep(nanoseconds: 2_600_000_000)
                            withAnimation { self.message = nil }
                        }
                }
            }
            .animation(.spring(response: 0.36, dampingFraction: 0.86), value: message)
    }
}

extension View {

    func toast(_ message: Binding<String?>) -> some View {
        modifier(ToastModifier(message: message))
    }

    func screenBackground() -> some View {
        background(Palette.background.ignoresSafeArea())
    }
}
