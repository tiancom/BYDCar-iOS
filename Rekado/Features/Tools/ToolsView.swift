import SwiftUI

struct ToolsView: View {

    var body: some View {
        ScrollView {
            VStack(spacing: 16) {
                NavigationLink {
                    SerialCheckerView()
                } label: {
                    serialCheckerCard
                }
                .buttonStyle(.plain)

                Text("The Android build keeps the same single tool here. Everything else lives under Payloads, Instructions and Logs.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, 4)
            }
            .padding(.horizontal, 20)
            .padding(.top, 8)
            .padding(.bottom, 40)
        }
        .screenBackground()
    }

    private var serialCheckerCard: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .top) {
                Text("Serial checker")
                    .font(.system(size: 22, weight: .semibold))
                    .foregroundStyle(.white)
                Spacer()
                Image(systemName: "chevron.right")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(.white.opacity(0.6))
            }

            Text("Check if your Nintendo Switch is vulnerable using your unit's serial number")
                .font(.system(size: 14))
                .foregroundStyle(.white.opacity(0.72))
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(22)
        .background(
            RoundedRectangle(cornerRadius: 22, style: .continuous)
                .fill(Color.adaptive(light: 0x006494, dark: 0x123A4E))
        )
    }
}
