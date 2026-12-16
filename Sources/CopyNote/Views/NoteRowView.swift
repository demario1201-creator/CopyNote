import SwiftUI
import AppKit

/// 单条便签行：单击复制内容并同步选中态；支持亮/暗模式玻璃卡片层次、键盘选中描边、
/// 原生 symbolEffect 复制微动画与悬停完整预览。
struct NoteRowView: View {
    let note: Note
    var compact: Bool = false
    var isSelected: Bool = false
    var onSelect: (() -> Void)? = nil
    var onEdit: () -> Void
    var onRequestDelete: () -> Bool   // 返回 true 则实际执行了删除（调用方已 store.delete）
    var onTogglePinned: () -> Void
    var onToggleLocked: () -> Void

    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @State private var copied = false
    @State private var hovered = false
    @State private var copyFeedbackTask: Task<Void, Never>?

    // 悬浮预览：鼠标移入正文时弹出完整内容的 popover
    @State private var contentHovered = false
    @State private var showPreview = false
    @State private var previewHovered = false
    @State private var previewHoverTask: Task<Void, Never>?

    private var theme: NoteColorTheme { NoteColorTheme(fromHex: note.colorHex) }
    private var copyText: String {
        note.content.isEmpty ? note.title : note.content
    }

    /// 便签是否有正文（空内容不弹预览）
    private var hasContent: Bool {
        !note.content.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    var body: some View {
        Group {
            if compact {
                compactBody
            } else {
                fullBodyCard
            }
        }
        .contentShape(Rectangle())
        .onHover { hovering in
            withAnimation(reduceMotion ? .easeInOut(duration: 0.12) : .easeOut(duration: 0.16)) {
                hovered = hovering
            }
        }
        .onTapGesture {
            onSelect?()
            ClipboardService.copy(copyText, noteID: note.id, noteTitle: note.title)
            triggerCopiedFeedback()
        }
        .accessibilityLabel("\(AppStrings.A11y.noteRow)：\(note.title.isEmpty ? AppStrings.MiniBar.untitled : note.title)")
        .accessibilityHint(AppStrings.A11y.noteRowHint)
    }

    // MARK: - Full（展开模式）—— 玻璃卡片 + 左侧色条 + 清晰键盘选中态

    private var fullBodyCard: some View {
        HStack(spacing: 0) {
            // F2：左侧竖条颜色指示器（选中或有色卡时显示）
            RoundedRectangle(cornerRadius: 1.5, style: .continuous)
                .fill(theme == .default ? Color.accentColor : theme.swatch)
                .frame(width: 3.5)
                .padding(.vertical, 6)
                .padding(.leading, 4)
                .opacity(theme != .default || isSelected ? 1 : 0)

            HStack(alignment: .top, spacing: 0) {
                VStack(alignment: .leading, spacing: 6) {
                    HStack(alignment: .center, spacing: 6) {
                        // F3：收藏按钮 + 锁定指示
                        HStack(spacing: 3) {
                            Button { withAnimation(.easeInOut(duration: 0.15)) { onTogglePinned() } } label: {
                                Image(systemName: note.isPinned ? "star.fill" : "star")
                                    .font(.system(size: 10.5))
                                    .foregroundStyle(note.isPinned ? Color.orange : Color.primary.opacity(0.5))
                            }
                            .buttonStyle(.plain)
                            .help(note.isPinned ? AppStrings.NoteAction.unfavorite : AppStrings.NoteAction.favorite)
                            .opacity(hovered || isSelected || note.isPinned ? 1 : 0.28)
                            .animation(.easeInOut(duration: 0.15), value: hovered || isSelected)

                            Button { withAnimation(.easeInOut(duration: 0.15)) { onToggleLocked() } } label: {
                                Image(systemName: note.isLocked ? "lock.fill" : "lock.open")
                                    .font(.system(size: 10.5))
                                    .foregroundStyle(note.isLocked ? Color(nsColor: .systemIndigo) : Color.primary.opacity(0.5))
                            }
                            .buttonStyle(.plain)
                            .help(note.isLocked ? AppStrings.NoteAction.unlock : AppStrings.NoteAction.lock)
                            .opacity(hovered || isSelected || note.isLocked ? 1 : 0.28)
                            .animation(.easeInOut(duration: 0.15), value: hovered || isSelected)
                        }

                        Text(note.title.isEmpty ? AppStrings.MiniBar.untitled : note.title)
                            .font(.system(size: 13.5, weight: .semibold, design: .rounded))
                            .lineLimit(1)

                        Spacer(minLength: 6)

                        // 复制成功轻胶囊（与 MiniBar 风格统一）
                        if copied {
                            HStack(spacing: 3) {
                                Image(systemName: "checkmark.circle.fill")
                                    .font(.system(size: 9.5, weight: .semibold))
                                Text(AppStrings.MiniBar.copied)
                                    .font(.system(size: 9.5, weight: .semibold))
                            }
                            .foregroundStyle(.white)
                            .padding(.horizontal, 7)
                            .padding(.vertical, 2)
                            .background(Capsule().fill(Color.green))
                            .transition(
                                reduceMotion
                                    ? .opacity
                                    : .opacity.combined(with: .scale(scale: 0.88)).combined(with: .move(edge: .trailing))
                            )
                        }

                        // 操作按钮：横排在右上，hovered / selected 才清晰显现
                        HStack(spacing: 4) {
                            copyIndicator
                            Button { onEdit() } label: {
                                Image(systemName: "pencil")
                                    .font(.system(size: 11))
                            }
                            .buttonStyle(.borderless)
                            .help(AppStrings.NoteAction.edit)
                            Button {
                                _ = onRequestDelete()
                            } label: {
                                Image(systemName: note.isLocked ? "trash.slash" : "trash")
                                    .font(.system(size: 11))
                                    .foregroundStyle(note.isLocked ? Color.red.opacity(0.65) : .primary)
                            }
                            .buttonStyle(.borderless)
                            .help(note.isLocked ? "\(AppStrings.NoteAction.delete)🔒" : AppStrings.NoteAction.delete)
                        }
                        .opacity(hovered || isSelected || copied ? 1 : 0.26)
                        .animation(.easeInOut(duration: 0.15), value: hovered || isSelected || copied)
                    }

                    // F1：Markdown 正文预览，最多 3 行
                    if hasContent {
                        Text(MarkdownRenderer.renderPreview(note.content, maxLength: 220))
                            .font(.system(size: 12, design: .rounded))
                            .foregroundStyle(.secondary)
                            .lineLimit(3)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .contentShape(Rectangle())
                            .onHover { hovering in handleContentHover(hovering) }
                            .popover(isPresented: $showPreview, arrowEdge: .top) {
                                contentPreviewPopover
                            }
                    }

                    HStack(alignment: .center, spacing: 8) {
                        if !note.tags.isEmpty {
                            HStack(spacing: 4) {
                                ForEach(Array(note.tags.prefix(3)), id: \.self) { tag in
                                    Text("#\(tag)")
                                        .font(.system(size: 10, weight: .medium))
                                        .padding(.horizontal, 6)
                                        .padding(.vertical, 1.5)
                                        .tagCapsuleStyle(.normal)
                                }
                                if note.tags.count > 3 {
                                    Text("+\(note.tags.count - 3)")
                                        .font(.system(size: 10, weight: .medium))
                                        .foregroundStyle(.secondary)
                                }
                            }
                        }
                        Spacer(minLength: 4)
                        Text(note.updatedAt, format: .dateTime.month().day().hour().minute())
                            .font(.system(size: 10))
                            .monospacedDigit()
                            .foregroundStyle(.tertiary)
                    }
                }
                .padding(.leading, 8)
            }
            .padding(.horizontal, 11)
            .padding(.vertical, 10)
        }
        .background(cardBackground)
        .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
        .overlay(cardBorderOverlay)
        .shadow(color: cardShadowColor,
                radius: hovered || isSelected ? 7 : 2.5,
                x: 0,
                y: hovered || isSelected ? 2.5 : 1)
        .scaleEffect(!reduceMotion && hovered ? 1.006 : 1)
        .animation(reduceMotion ? .easeInOut(duration: 0.12) : .spring(response: 0.24, dampingFraction: 0.82), value: hovered)
        .animation(.easeInOut(duration: 0.16), value: isSelected)
    }

    private var cardBackground: some View {
        let isDark = (colorScheme == .dark)
        let baseFill = theme.cardTint(for: colorScheme)
        return ZStack {
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .fill(baseFill)
            if note.isPinned {
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .fill(Color.orange.opacity(isDark ? 0.08 : 0.05))
            }
            if isSelected {
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .fill(Color.accentColor.opacity(isDark ? 0.13 : 0.07))
            }
            if copied {
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .fill(Color.green.opacity(isDark ? 0.14 : 0.09))
            } else if hovered {
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .fill(Color.primary.opacity(isDark ? 0.045 : 0.025))
            }
        }
    }

    @ViewBuilder
    private var cardBorderOverlay: some View {
        let shape = RoundedRectangle(cornerRadius: 10, style: .continuous)
        if copied {
            shape.stroke(Color.green.opacity(0.75), lineWidth: 1.35)
        } else if isSelected {
            shape.stroke(Color.accentColor.opacity(0.75), lineWidth: 1.35)
        } else if note.isPinned {
            shape.stroke(Color.orange.opacity(colorScheme == .dark ? 0.55 : 0.45), lineWidth: 0.9)
        } else if colorScheme == .dark {
            // 暗黑模式下用顶亮底隐细描边撑出原生毛玻璃立体感
            shape.stroke(
                LinearGradient(
                    colors: [Color.white.opacity(hovered ? 0.22 : 0.14), Color.white.opacity(0.04)],
                    startPoint: .top,
                    endPoint: .bottom
                ),
                lineWidth: 0.6
            )
        } else {
            shape.stroke(Color.primary.opacity(hovered ? 0.13 : 0.07), lineWidth: 0.6)
        }
    }

    private var cardShadowColor: Color {
        if colorScheme == .dark {
            return .black.opacity(hovered || isSelected ? 0.34 : 0.18)
        }
        return .black.opacity(hovered || isSelected ? 0.09 : 0.035)
    }

    private var copyIndicator: some View {
        Image(systemName: copied ? "checkmark.circle.fill" : "doc.on.doc")
            .font(.system(size: 11))
            .foregroundStyle(copied ? .green : .secondary)
            .contentTransition(.symbolEffect(.replace))
            .scaleEffect(!reduceMotion && copied ? 1.15 : 1.0)
            .animation(reduceMotion ? .easeInOut(duration: 0.12) : .spring(response: 0.25, dampingFraction: 0.58), value: copied)
    }

    // MARK: - Compact（折叠模式）

    private var compactBody: some View {
        let isDark = (colorScheme == .dark)
        return HStack(spacing: 6) {
            Circle()
                .fill(theme.swatch)
                .frame(width: 6.5, height: 6.5)
                .opacity(theme == .default ? 0 : 1)

            Image(systemName: note.isPinned ? "star.fill" : "star")
                .font(.system(size: 9))
                .foregroundStyle(note.isPinned ? .orange : .clear)
                .frame(width: 10)

            Image(systemName: copied ? "checkmark.circle.fill" : "doc.on.doc.fill")
                .font(.system(size: 10.5))
                .foregroundStyle(copied ? .green : .secondary)
                .contentTransition(.symbolEffect(.replace))

            Text(note.title.isEmpty ? AppStrings.MiniBar.untitled : note.title)
                .font(.system(size: 12, weight: .medium, design: .rounded))
                .lineLimit(1)
                .truncationMode(.tail)

            if !note.content.isEmpty {
                Text("·")
                    .font(.system(size: 10))
                    .foregroundStyle(.tertiary)
                Text(note.content)
                    .font(.system(size: 11))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                    .truncationMode(.tail)
                    .layoutPriority(-1)
            }

            Spacer(minLength: 4)

            if !note.tags.isEmpty {
                Text("#\(note.tags.first ?? "")")
                    .font(.system(size: 9.5, weight: .medium))
                    .padding(.horizontal, 5)
                    .padding(.vertical, 1)
                    .tagCapsuleStyle(.normal)
                if note.tags.count > 1 {
                    Text("+\(note.tags.count - 1)")
                        .font(.system(size: 9.5))
                        .foregroundStyle(.secondary)
                }
            }

            Text(note.updatedAt, format: .dateTime.month().day())
                .font(.system(size: 9.5))
                .monospacedDigit()
                .foregroundStyle(.tertiary)

            if note.isLocked {
                Image(systemName: "lock.fill")
                    .font(.system(size: 9))
                    .foregroundStyle(Color(nsColor: .systemIndigo).opacity(0.75))
            }

            if hovered || isSelected {
                Button { onEdit() } label: {
                    Image(systemName: "pencil").font(.system(size: 10))
                }
                .buttonStyle(.borderless)
                .help(AppStrings.NoteAction.edit)

                Button { _ = onRequestDelete() } label: {
                    Image(systemName: note.isLocked ? "trash.slash" : "trash").font(.system(size: 10))
                }
                .buttonStyle(.borderless)
                .help(note.isLocked ? "\(AppStrings.NoteAction.delete)🔒" : AppStrings.NoteAction.delete)
                .transition(.opacity)
            }
        }
        .padding(.vertical, 5.5)
        .padding(.horizontal, 9)
        .background(
            RoundedRectangle(cornerRadius: 7, style: .continuous)
                .fill(compactBackgroundFill(isDark: isDark))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 7, style: .continuous)
                .stroke(compactBorderColor, lineWidth: copied || isSelected ? 1.2 : (note.isPinned ? 0.9 : 0.5))
        )
        .scaleEffect(!reduceMotion && hovered ? 1.004 : 1)
        .animation(.easeOut(duration: 0.14), value: hovered)
        .animation(.easeInOut(duration: 0.14), value: isSelected)
    }

    private func compactBackgroundFill(isDark: Bool) -> Color {
        if copied { return Color.green.opacity(isDark ? 0.14 : 0.09) }
        if isSelected { return Color.accentColor.opacity(isDark ? 0.16 : 0.09) }
        if hovered { return theme == .default ? Color.primary.opacity(isDark ? 0.07 : 0.04) : theme.cardTint(for: colorScheme) }
        return theme.cardTint(for: colorScheme).opacity(isDark ? 0.65 : 0.55)
    }

    private var compactBorderColor: Color {
        if copied { return Color.green.opacity(0.7) }
        if isSelected { return Color.accentColor.opacity(0.75) }
        if note.isPinned { return Color.orange.opacity(0.45) }
        return Color.primary.opacity(colorScheme == .dark ? 0.09 : 0.05)
    }

    // MARK: - 悬浮预览（鼠标移入正文 → popover 展示完整内容）

    private func handleContentHover(_ hovering: Bool) {
        guard hasContent else { return }
        contentHovered = hovering
        previewHoverTask?.cancel()
        if hovering {
            previewHoverTask = Task {
                try? await Task.sleep(for: .milliseconds(280))
                guard !Task.isCancelled, contentHovered else { return }
                withAnimation(.easeInOut(duration: 0.2)) { showPreview = true }
            }
        } else {
            previewHoverTask = Task {
                try? await Task.sleep(for: .milliseconds(130))
                guard !Task.isCancelled, !previewHovered else { return }
                withAnimation(.easeInOut(duration: 0.16)) { showPreview = false }
            }
        }
    }

    private var contentPreviewPopover: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 10) {
                if !note.title.isEmpty {
                    HStack(spacing: 6) {
                        RoundedRectangle(cornerRadius: 1.5, style: .continuous)
                            .fill(theme.swatch)
                            .frame(width: 3, height: 14)
                            .opacity(theme == .default ? 0 : 1)
                        Text(note.title)
                            .font(.system(size: 13, weight: .semibold, design: .rounded))
                    }
                    Divider().opacity(0.4)
                }
                Text(MarkdownRenderer.render(note.content))
                    .font(.system(size: 13, design: .rounded))
                    .textSelection(.enabled)
            }
            .padding(16)
            .frame(maxWidth: 360, alignment: .leading)
        }
        .frame(maxHeight: 400)
        .onHover { hovering in
            previewHovered = hovering
            if !hovering {
                withAnimation(.easeInOut(duration: 0.16)) { showPreview = false }
            }
        }
    }

    // MARK: - 复制成功反馈（可取消延迟，连点不闪烁）

    private func triggerCopiedFeedback() {
        copyFeedbackTask?.cancel()
        withAnimation(reduceMotion ? .easeInOut(duration: 0.12) : .spring(response: 0.24, dampingFraction: 0.68)) {
            copied = true
        }
        copyFeedbackTask = Task {
            try? await Task.sleep(for: .milliseconds(850))
            guard !Task.isCancelled else { return }
            await MainActor.run {
                withAnimation(.easeInOut(duration: 0.25)) {
                    copied = false
                }
            }
        }
    }
}
