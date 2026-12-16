import Observation
import SwiftUI

/// 窗口协调器向迷你悬浮条同步的展示状态：停靠边缘、窥视态与吸附落位脉冲计数。
@Observable
final class MiniBarPresentationState {
    var edge: MiniEdge = .right
    var isPeeking: Bool = false
    var snapPulseCount: Int = 0
}

/// 迷你悬浮条视图（纯展示 + 轻交互）。拖动由宿主 MiniContainerView 处理，
/// 悬停窥视由 WindowCoordinator 驱动面板 frame（rest 56 ↔ peek 180）。
/// 布局采用单一 HStack，按停靠边缘自动镜像：侧边栏固定贴外侧屏幕边缘，便签列表向屏内平滑展开。
struct MiniBarView: View {
    @Environment(NoteStore.self) private var store
    @Environment(MiniBarPresentationState.self) private var miniState
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @State private var flashedNoteID: UUID? = nil
    @State private var flashResetTask: Task<Void, Never>?
    @State private var snapGlow = false

    /// 「最近便签」= 按 updatedAt 降序（最新在前），与 store 的置顶优先排序解耦。
    private var recentNotes: [Note] {
        store.notes.sorted { $0.updatedAt > $1.updatedAt }
    }

    /// peek 栏列表顺序：置顶便签优先，组内按 updatedAt 降序。
    private var peekNotes: [Note] {
        store.notes.sorted { a, b in
            if a.isPinned != b.isPinned { return a.isPinned && !b.isPinned }
            return a.updatedAt > b.updatedAt
        }
    }

    /// 色卡去重源：按颜色去重后的最近便签（一个唯一颜色一个圆点）。
    private var swatchNotes: [Note] {
        var seen = Set<String>()
        var result: [Note] = []
        for note in recentNotes {
            if seen.insert(note.colorHex).inserted {
                result.append(note)
            }
        }
        return result
    }

    private func notesWithColor(_ hex: String) -> [Note] {
        store.notes
            .filter { $0.colorHex == hex }
            .sorted { $0.updatedAt > $1.updatedAt }
    }

    var body: some View {
        GeometryReader { geo in
            let progress = min(1, max(0, (geo.size.width - 56) / (EdgeSnapService.peekWidth - 56)))
            let showList = geo.size.width > 64

            HStack(spacing: 0) {
                if miniState.edge == .right {
                    if showList {
                        peekListColumn(progress: progress, leadingSlide: true)
                        verticalDivider(opacity: progress)
                    }
                    sidebarColumn
                } else {
                    sidebarColumn
                    if showList {
                        verticalDivider(opacity: progress)
                        peekListColumn(progress: progress, leadingSlide: false)
                    }
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: miniState.edge == .right ? .trailing : .leading)
            .clipped()
        }
        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .stroke(borderStrokeColor, lineWidth: snapGlow ? 1.4 : 0.6)
        )
        .onChange(of: miniState.snapPulseCount) { _, _ in
            triggerSnapGlow()
        }
    }

    private var borderStrokeColor: Color {
        if snapGlow {
            return Color.accentColor.opacity(0.75)
        }
        return colorScheme == .dark ? Color.white.opacity(0.14) : Color.primary.opacity(0.08)
    }

    // MARK: - 固定侧边色点栏（始终 56px、4 点不跳变）

    private var sidebarColumn: some View {
        VStack(spacing: 0) {
            dragBar
                .padding(.top, 8)
                .padding(.bottom, 6)
            Image(systemName: "note.text")
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(.tint)
                .padding(.bottom, 8)
            recentSwatches(maxCount: 4)
                .padding(.horizontal, 10)
            Spacer(minLength: 4)
            countBadge
                .padding(.bottom, 10)
        }
        .frame(width: 56)
        .frame(maxHeight: .infinity, alignment: .top)
        .contentShape(Rectangle())
        .onTapGesture { postSidebarTap() }
    }

    private func verticalDivider(opacity: CGFloat) -> some View {
        Rectangle()
            .fill(Color.primary.opacity(0.09 * opacity))
            .frame(width: 0.5)
            .padding(.vertical, 10)
            .allowsHitTesting(false)
    }

    // MARK: - 平滑展开的便签列表栏

    private func peekListColumn(progress: CGFloat, leadingSlide: Bool) -> some View {
        let slideOffset: CGFloat = reduceMotion ? 0 : (1 - progress) * (leadingSlide ? 10 : -10)
        return VStack(alignment: .leading, spacing: 0) {
            if store.notes.isEmpty {
                VStack(spacing: 6) {
                    Image(systemName: "square.and.pencil")
                        .font(.system(size: 14))
                        .foregroundStyle(.tertiary)
                    Text(AppStrings.MiniBar.noNotes)
                        .font(.system(size: 11, weight: .medium))
                        .foregroundStyle(.secondary)
                    Text(AppStrings.MiniBar.createFirst)
                        .font(.system(size: 10))
                        .foregroundStyle(.tertiary)
                        .multilineTextAlignment(.center)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .center)
            } else {
                ScrollView(showsIndicators: false) {
                    LazyVStack(alignment: .leading, spacing: 2) {
                        ForEach(Array(peekNotes.enumerated()), id: \.element.id) { idx, note in
                            let isFlashing = flashedNoteID == note.id
                            MiniPeekNoteRow(note: note, isFlashing: isFlashing)
                                .contentShape(Rectangle())
                                .onTapGesture {
                                    quickCopy(note)
                                }
                            if idx < peekNotes.count - 1 {
                                Divider().opacity(0.28).padding(.leading, 18)
                            }
                        }
                    }
                }
            }
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 10)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .opacity(Double(min(1, progress * 1.25)))
        .offset(x: slideOffset)
    }

    // MARK: - 共用小部件

    private var dragBar: some View {
        HStack(spacing: 4) {
            Circle().fill(Color.primary.opacity(0.35)).frame(width: 4, height: 4)
            Circle().fill(Color.primary.opacity(0.35)).frame(width: 4, height: 4)
        }
        .padding(.vertical, 4)
        .accessibilityLabel(AppStrings.A11y.dragBar)
    }

    private var countBadge: some View {
        Text("\(store.notes.count)")
            .font(.caption2.weight(.semibold))
            .monospacedDigit()
            .foregroundStyle(.primary)
            .padding(.horizontal, 8)
            .padding(.vertical, 2)
            .background(
                Capsule()
                    .fill(.tint.opacity(0.2))
                    .overlay(Capsule().stroke(.tint.opacity(0.4), lineWidth: 0.5))
            )
    }

    @ViewBuilder
    private func recentSwatches(maxCount: Int) -> some View {
        let swatches = Array(swatchNotes.prefix(maxCount))
        if swatches.isEmpty {
            HStack(spacing: 4) {
                Circle().fill(Color.primary.opacity(0.10)).frame(width: 10, height: 10)
                Circle().fill(Color.primary.opacity(0.08)).frame(width: 8, height: 8)
            }
        } else {
            VStack(spacing: 5) {
                ForEach(swatches, id: \.id) { note in
                    MiniSwatchDot(
                        note: note,
                        allNotes: notesWithColor(note.colorHex),
                        flashedNoteID: $flashedNoteID,
                        onQuickCopy: { quickCopy($0) }
                    )
                }
                ForEach(0..<max(0, maxCount - swatches.count), id: \.self) { _ in
                    Circle()
                        .fill(Color.primary.opacity(0.06))
                        .frame(width: 14, height: 14)
                        .opacity(0.3)
                }
            }
        }
    }

    // MARK: - Actions

    private func quickCopy(_ note: Note) {
        let text = note.content.isEmpty ? note.title : note.content
        ClipboardService.copy(text, noteID: note.id, noteTitle: note.title)
        flashResetTask?.cancel()
        flashedNoteID = note.id
        flashResetTask = Task {
            try? await Task.sleep(for: .milliseconds(900))
            guard !Task.isCancelled else { return }
            await MainActor.run {
                if flashedNoteID == note.id {
                    flashedNoteID = nil
                }
            }
        }
    }

    private func triggerSnapGlow() {
        withAnimation(.easeOut(duration: 0.12)) {
            snapGlow = true
        }
        Task {
            try? await Task.sleep(for: .milliseconds(260))
            await MainActor.run {
                withAnimation(.easeOut(duration: 0.3)) {
                    snapGlow = false
                }
            }
        }
    }

    private func postSidebarTap() {
        NotificationCenter.default.post(name: .miniBarSidebarTapped, object: nil)
    }
}

/// 迷你条色卡圆点：点击复制最近一条，右键菜单选择该色全部便签。
private struct MiniSwatchDot: View {
    let note: Note
    let allNotes: [Note]
    @Binding var flashedNoteID: UUID?
    var onQuickCopy: (Note) -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var isHovered = false

    var body: some View {
        let theme = NoteColorTheme(fromHex: note.colorHex)
        let isFlashing = flashedNoteID == note.id
        Circle()
            .fill(theme.swatch)
            .overlay(Circle().stroke(theme.swatchStroke, lineWidth: 0.5))
            .overlay(
                Circle().stroke(
                    isFlashing ? Color.green : (isHovered ? Color.primary.opacity(0.35) : .clear),
                    lineWidth: isFlashing ? 1.8 : (isHovered ? 1.2 : 0)
                )
            )
            .frame(width: 14, height: 14)
            .overlay(alignment: .topTrailing) {
                if note.isPinned {
                    Circle()
                        .fill(Color.orange)
                        .frame(width: 5, height: 5)
                        .padding(.top, -1)
                        .padding(.trailing, -1)
                }
            }
            .scaleEffect(!reduceMotion && isFlashing ? 1.18 : (!reduceMotion && isHovered ? 1.1 : 1.0))
            .animation(.spring(response: 0.24, dampingFraction: 0.65), value: isFlashing)
            .animation(.easeOut(duration: 0.14), value: isHovered)
            .contentShape(Circle())
            .onHover { isHovered = $0 }
            .onTapGesture { onQuickCopy(note) }
            .accessibilityLabel("\(AppStrings.A11y.swatchCopy)：\(note.title.isEmpty ? AppStrings.MiniBar.untitled : note.title)")
            .contextMenu {
                ForEach(allNotes, id: \.id) { n in
                    Button {
                        onQuickCopy(n)
                    } label: {
                        Label(n.title.isEmpty ? AppStrings.MiniBar.untitled : n.title,
                              systemImage: "doc.on.clipboard")
                    }
                }
            }
    }
}

/// 通知名：MiniBarView 中侧边区域被点击 → WindowCoordinator 执行 expand
extension Notification.Name {
    static let miniBarSidebarTapped = Notification.Name("CopyNote.miniBarSidebarTapped")
}

/// 迷你 peek 态单条便签行：带 hover 高亮反馈、按压回弹微动效与「✓ 已复制」胶囊。
private struct MiniPeekNoteRow: View {
    let note: Note
    var isFlashing: Bool = false

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var isHovered = false

    var body: some View {
        let theme = NoteColorTheme(fromHex: note.colorHex)
        HStack(alignment: .top, spacing: 6) {
            Circle()
                .fill(theme.swatch)
                .overlay(Circle().stroke(theme.swatchStroke, lineWidth: 0.5))
                .frame(width: 9.5, height: 9.5)
                .padding(.top, 4)

            VStack(alignment: .leading, spacing: 2) {
                HStack(alignment: .center, spacing: 4) {
                    Text(note.title.isEmpty ? AppStrings.MiniBar.untitled : note.title)
                        .font(.system(size: 11, weight: .semibold))
                        .lineLimit(1)
                        .foregroundStyle(.primary)
                    Spacer(minLength: 0)
                }

                if !note.tags.isEmpty {
                    CompactTagLine(tags: note.tags)
                } else {
                    Text(contentPreviewOneLine(note.content))
                        .font(.system(size: 10))
                        .lineLimit(1)
                        .truncationMode(.tail)
                        .foregroundStyle(.secondary)
                }
            }
        }
        .padding(.vertical, 4)
        .padding(.horizontal, 5)
        .background(
            RoundedRectangle(cornerRadius: 7, style: .continuous)
                .fill(isFlashing
                      ? Color.green.opacity(0.18)
                      : (isHovered ? Color.primary.opacity(0.07) : Color.clear))
                .animation(.easeOut(duration: 0.14), value: isHovered)
                .animation(.easeInOut(duration: 0.15), value: isFlashing)
        )
        .overlay(
            HStack(spacing: 2) {
                Image(systemName: "checkmark.circle.fill")
                    .font(.system(size: 9.5, weight: .semibold))
                Text(AppStrings.MiniBar.copied)
                    .font(.system(size: 9, weight: .semibold))
            }
            .foregroundStyle(.white)
            .padding(.horizontal, 6)
            .padding(.vertical, 2)
            .background(
                Capsule().fill(Color.green)
                    .shadow(color: Color.green.opacity(0.35), radius: 3, x: 0, y: 1)
            )
            .padding(.trailing, 3)
            .opacity(isFlashing ? 1 : 0)
            .offset(x: reduceMotion ? 0 : (isFlashing ? 0 : 12))
            .animation(.spring(response: 0.26, dampingFraction: 0.8), value: isFlashing),
            alignment: .trailing
        )
        .onHover { isHovered = $0 }
        .modifier(CopyFlashBounce(isActive: isFlashing))
    }
}

/// flash 激活时的真实轻按压回弹（0.975 → 1.012 → 1.0），支持 Reduce Motion 自动静默。
private struct CopyFlashBounce: ViewModifier {
    let isActive: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var scale: CGFloat = 1.0
    @State private var bounceTask: Task<Void, Never>?

    func body(content: Content) -> some View {
        content
            .scaleEffect(reduceMotion ? 1.0 : scale)
            .onChange(of: isActive) { _, newValue in
                bounceTask?.cancel()
                guard newValue, !reduceMotion else {
                    scale = 1.0
                    return
                }
                withAnimation(.easeOut(duration: 0.06)) {
                    scale = 0.975
                }
                bounceTask = Task {
                    try? await Task.sleep(for: .milliseconds(60))
                    guard !Task.isCancelled else { return }
                    await MainActor.run {
                        withAnimation(.spring(response: 0.22, dampingFraction: 0.62)) {
                            scale = 1.012
                        }
                    }
                    try? await Task.sleep(for: .milliseconds(160))
                    guard !Task.isCancelled else { return }
                    await MainActor.run {
                        withAnimation(.easeOut(duration: 0.16)) {
                            scale = 1.0
                        }
                    }
                }
            }
    }
}

/// 便签行内单行紧凑标签（最多前 3 个 +N）
private struct CompactTagLine: View {
    let tags: [String]

    var body: some View {
        let visible = Array(tags.prefix(3))
        let extras = max(0, tags.count - 3)
        HStack(spacing: 3) {
            ForEach(visible, id: \.self) { t in
                Text("#\(t)")
                    .font(.system(size: 8.5, weight: .medium))
                    .foregroundStyle(Color.primary.opacity(0.72))
                    .padding(.horizontal, 5)
                    .padding(.vertical, 1)
                    .background(Capsule().fill(Color.primary.opacity(0.06)))
                    .lineLimit(1)
            }
            if extras > 0 {
                Text("+\(extras)")
                    .font(.system(size: 8.5))
                    .foregroundStyle(.tertiary)
                    .padding(.horizontal, 4)
                    .padding(.vertical, 1)
                    .background(Capsule().fill(Color.primary.opacity(0.04)))
            }
        }
    }
}

/// 内容单行预览：首段非空行 → 去换行空白 → 90 字截断
private func contentPreviewOneLine(_ content: String) -> String {
    let firstLine = content
        .split(whereSeparator: { $0.isNewline })
        .first(where: { !$0.trimmingCharacters(in: .whitespaces).isEmpty })
        .map(String.init)
        ?? content
    let oneLiner = firstLine.replacingOccurrences(of: #"\s+"#, with: " ", options: .regularExpression)
        .trimmingCharacters(in: .whitespacesAndNewlines)
    if oneLiner.isEmpty { return AppStrings.MiniBar.emptyContent }
    let limit = 90
    if oneLiner.count <= limit { return oneLiner }
    let idx = oneLiner.index(oneLiner.startIndex, offsetBy: limit)
    return String(oneLiner[..<idx]) + "…"
}
