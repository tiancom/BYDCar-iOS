import SwiftUI

struct LogsView: View {

    @EnvironmentObject private var logs: LogStore

    var body: some View {
        ScrollView {
            LazyVStack(spacing: 10) {
                ForEach(logs.entries.reversed()) { entry in
                    logRow(entry)
                }
            }
            .padding(.horizontal, 20)
            .padding(.top, 8)
            .padding(.bottom, 120)
        }
        .screenBackground()
        .overlay(alignment: .bottomTrailing) {
            FloatingActionButton(systemImage: "trash", label: "Clear logs", prominent: false) {
                logs.clear()
            }
            .padding(.trailing, 20)
            .padding(.bottom, 20)
        }
    }

    private func logRow(_ entry: LogEntry) -> some View {
        HStack(alignment: .top, spacing: 0) {
            RoundedRectangle(cornerRadius: 2, style: .continuous)
                .fill(entry.level == .error ? Palette.danger : Palette.accent)
                .frame(width: 4)

            VStack(alignment: .leading, spacing: 3) {
                Text(entry.date.formatted(date: .omitted, time: .standard))
                    .font(.system(size: 11, design: .monospaced))
                    .foregroundStyle(.tertiary)
                Text(entry.message)
                    .font(.system(size: 13.5, design: .monospaced))
                    .foregroundStyle(.primary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(.vertical, 12)
            .padding(.horizontal, 12)

            Spacer(minLength: 0)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .fill(Palette.card)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .strokeBorder(Palette.outline, lineWidth: 1)
        )
        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
    }
}
