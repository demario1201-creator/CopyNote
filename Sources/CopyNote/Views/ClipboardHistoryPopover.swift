import SwiftUI

/// F4 复制历史 Popover：直接观察 @Observable 的 ClipboardHistoryStore。
struct ClipboardHistoryPopover: View {
    private let historyStore = ClipboardHistoryStore.shared

    var body: some View {
        let items = historyStore.items
        VStack(alignment: .leading, spacing: 0) {
            header(isEmpty: items.isEmpty)
            Divider()
            if items.isEmpty {
                emptyTip
            } else {
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 0) {
                        ForEach(Array(items.enumerated()), id: \.element.id) { idx, item in
                            ClipboardHistoryRow(item: item) {
                                _ = historyStore.recopy(item)
                            }
                            if idx < items.count - 1 {
                                Divider().opacity(0.4).padding(.leading, 38)
                            }
                        }
                    }
                    .padding(.vertical, 4)
                }
                .frame(minWidth: 360, minHeight: 240, idealHeight: 360)
            }
        }
        .frame(width: 380)
    }

    private func header(isEmpty: Bool) -> some View {
        HStack(spacing: 6) {
            Label(AppStrings.History.title, systemImage: "clock.arrow.circlepath")
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(.primary.opacity(0.85))
            Spacer(minLength: 0)
            Button {
                historyStore.removeAll()
            } label: {
                Label(AppStrings.History.clear, systemImage: "trash")
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(isEmpty ? Color.secondary.opacity(0.55) : Color.red.opacity(0.85))
            }
            .buttonStyle(.borderless)
            .disabled(isEmpty)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 9)
    }

    private var emptyTip: some View {
        VStack(spacing: 8) {
            Image(systemName: "doc.on.clipboard")
                .font(.system(size: 28))
                .foregroundStyle(.tertiary)
            Text(AppStrings.History.empty)
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(.secondary)
            Text(AppStrings.History.emptyHint)
                .font(.system(size: 10))
                .foregroundStyle(.tertiary)
        }
        .frame(height: 220)
        .frame(maxWidth: .infinity)
    }
}

private struct ClipboardHistoryRow: View {
    let item: ClipboardHistoryItem
    var onRecopy: () -> Void
    @State private var hovered = false
    @State private var flashCopied = false

    var body: some View {
        HStack(alignment: .top, spacing: 8) {
            let indexColor = Color(nsColor: NSColor.controlAccentColor)
            ZStack {
                Circle()
                    .fill(indexColor.opacity(0.12))
                    .frame(width: 22, height: 22)
                Image(systemName: "doc.on.doc")
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundStyle(indexColor)
            }
            .padding(.top, 4)

            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 6) {
                    Text(item.noteTitle.isEmpty ? AppStrings.History.emptyNote : item.noteTitle)
                        .font(.system(size: 12, weight: .semibold))
                        .lineLimit(1)
                        .foregroundStyle(.primary)
                    if item.contentSnapshot.isEmpty {
                        Text(AppStrings.History.emptyContent)
                            .font(.system(size: 9))
                            .padding(.horizontal, 4)
                            .padding(.vertical, 0.5)
                            .background(Capsule().fill(Color.primary.opacity(0.06)))
                            .foregroundStyle(.tertiary)
                    }
                    Spacer(minLength: 0)
                    Text(Self.timeFormat(item.copiedAt))
                        .font(.system(size: 9.5))
                        .foregroundStyle(.tertiary)
                }

                Text(Self.preview(item.contentSnapshot))
                    .font(.system(size: 11))
                    .lineLimit(2, reservesSpace: false)
                    .truncationMode(.tail)
                    .foregroundStyle(.secondary)
            }

            Button {
                onRecopy()
                flash()
            } label: {
                Label {
                    Text(flashCopied ? AppStrings.History.copied : AppStrings.History.recopy)
                        .font(.system(size: 10, weight: .semibold))
                } icon: {
                    Image(systemName: flashCopied ? "checkmark.circle.fill" : "doc.on.doc.fill")
                        .font(.system(size: 11, weight: .semibold))
                }
                .foregroundStyle(flashCopied ? .green : Color(nsColor: NSColor.controlAccentColor))
                .padding(.horizontal, 8)
                .padding(.vertical, 3)
                .background(
                    Capsule().fill(Color(nsColor: NSColor.controlAccentColor).opacity(0.09))
                )
            }
            .buttonStyle(.plain)
            .help(AppStrings.History.recopyHint)
            .padding(.top, 2)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 7)
        .background(
            RoundedRectangle(cornerRadius: 7, style: .continuous)
                .fill(flashCopied ? Color.green.opacity(0.14) : (hovered ? Color.primary.opacity(0.04) : Color.clear))
        )
        .animation(.easeInOut(duration: 0.15), value: hovered)
        .animation(.easeInOut(duration: 0.18), value: flashCopied)
        .contentShape(Rectangle())
        .onTapGesture {
            onRecopy()
            flash()
        }
        .onHover { h in withAnimation(.easeInOut(duration: 0.14)) { hovered = h } }
    }

    private func flash() {
        withAnimation(.easeInOut(duration: 0.18)) {
            flashCopied = true
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.9) {
            withAnimation(.easeInOut(duration: 0.2)) { flashCopied = false }
        }
    }

    private static func preview(_ text: String) -> String {
        let s = text
            .replacingOccurrences(of: "\n+", with: " ", options: .regularExpression)
            .trimmingCharacters(in: .whitespacesAndNewlines)
        if s.isEmpty { return AppStrings.History.emptyContent }
        if s.count > 180 {
            let i = s.index(s.startIndex, offsetBy: 180)
            return String(s[..<i]) + "…"
        }
        return s
    }

    private static let timeFmt: DateFormatter = {
        let d = DateFormatter()
        d.dateFormat = "HH:mm"
        return d
    }()

    private static let fullFmt: DateFormatter = {
        let d = DateFormatter()
        d.dateFormat = "MM-dd HH:mm"
        return d
    }()

    private static func timeFormat(_ date: Date) -> String {
        let cal = Calendar.current
        if cal.isDateInToday(date) { return timeFmt.string(from: date) }
        if cal.isDateInYesterday(date) { return AppStrings.History.yesterday + " " + timeFmt.string(from: date) }
        let comps = cal.dateComponents([.day], from: date, to: Date())
        if let d = comps.day, d >= 2 && d < 7 { return "\(d)\(AppStrings.History.daysAgo)" }
        return fullFmt.string(from: date)
    }
}
