import SwiftUI

/// 主窗口顶部工具栏与共用悬浮交互控件。
struct MainToolbarView: View {
    @Environment(NoteStore.self) private var store

    @Binding var showHistory: Bool
    @Binding var isGrouped: Bool
    @Binding var isCompact: Bool
    @Binding var isPinned: Bool

    var onNewNote: () -> Void
    var onSetPin: (Bool) -> Void
    var onHide: () -> Void

    var body: some View {
        HStack(spacing: 4) {
            Image(nsImage: AppIconFactory.makeStatusBarImage(length: 16))
            Text("CopyNote")
                .font(.system(size: 13, weight: .semibold))
                .lineLimit(1)
                .foregroundStyle(.primary.opacity(0.85))
                .layoutPriority(1)
            Spacer(minLength: 4)

            ToolbarHoverButton(title: AppStrings.Toolbar.newNote, systemImage: "plus", action: onNewNote)

            Menu {
                Button { ImportExportService.exportAll(store.notes) } label: {
                    Label(AppStrings.App.exportAll, systemImage: "square.and.arrow.up")
                }
                Button { let _ = ImportExportService.importNotes(store: store) } label: {
                    Label(AppStrings.App.importJSON, systemImage: "square.and.arrow.down")
                }
            } label: {
                ToolbarHoverButtonLabel(systemImage: "square.and.arrow.up.on.square",
                                        title: AppStrings.Toolbar.importExport)
            }
            .menuStyle(.borderlessButton)
            .menuIndicator(.hidden)
            .frame(width: 28, height: 28)

            // F4：复制历史 Popover 入口（⌘⇧V）
            Button {
                withAnimation(.easeInOut(duration: 0.2)) { showHistory.toggle() }
            } label: {
                Image(systemName: "clock.arrow.circlepath")
                    .font(.system(size: 13))
                    .frame(width: 28, height: 28)
            }
            .buttonStyle(ToolbarHoverButtonStyle())
            .help(AppStrings.Toolbar.clipboardHistory)
            .popover(isPresented: $showHistory, arrowEdge: .bottom) {
                ClipboardHistoryPopover()
            }

            Menu {
                Picker(AppStrings.Toolbar.sort, selection: Binding(
                    get: { store.sortOrder },
                    set: { newValue in withAnimation(.easeInOut(duration: 0.3)) { store.setSortOrder(newValue) } }
                )) {
                    ForEach(NoteStore.SortOrder.allCases) { order in
                        Label(order.localizedName, systemImage: order.symbol).tag(order)
                    }
                }
                .labelsHidden()
            } label: {
                ToolbarHoverButtonLabel(systemImage: "arrow.up.arrow.down", title: AppStrings.Toolbar.sort)
            } primaryAction: {
                let cases = NoteStore.SortOrder.allCases
                if let i = cases.firstIndex(of: store.sortOrder) {
                    withAnimation(.easeInOut(duration: 0.3)) {
                        store.setSortOrder(cases[(i + 1) % cases.count])
                    }
                }
            }
            .menuStyle(.borderlessButton)
            .menuIndicator(.hidden)
            .frame(width: 28, height: 28)

            // F6：分组视图开关（按标签分组）
            HoverableToolbarToggle(isOn: $isGrouped,
                                   onTitle: AppStrings.Toolbar.ungroup,
                                   offTitle: AppStrings.Toolbar.groupByTag,
                                   onImage: "list.bullet.indent",
                                   offImage: "folder")

            HoverableToolbarToggle(isOn: $isCompact,
                                   onTitle: AppStrings.Toolbar.expanded,
                                   offTitle: AppStrings.Toolbar.compact,
                                   onImage: "rectangle.compress.vertical",
                                   offImage: "rectangle.expand.vertical")

            HoverableToolbarToggle(isOn: $isPinned,
                                   onTitle: AppStrings.Toolbar.unpinWindow,
                                   offTitle: AppStrings.Toolbar.pinWindow,
                                   onImage: "pin.fill",
                                   offImage: "pin",
                                   onChange: { onSetPin(isPinned) })

            ToolbarHoverButton(title: AppStrings.Toolbar.hideMini,
                               systemImage: "sidebar.right",
                               action: onHide)

            // 齿轮 → 打开设置窗口
            ToolbarHoverButton(title: AppStrings.Settings.title, systemImage: "gearshape") {
                AppDelegate.shared?.showSettings()
            }
        }
        .padding(.horizontal, 12)
        .padding(.top, 10)
        .padding(.bottom, 6)
    }
}

// MARK: - 工具栏按钮共用组件（A4 hover 微交互）

struct ToolbarHoverButtonStyle: ButtonStyle {
    @State private var hovered = false

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .background(
                (hovered ? Color.accentColor.opacity(0.12) : Color.clear),
                in: RoundedRectangle(cornerRadius: 6, style: .continuous)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 6, style: .continuous)
                    .stroke((hovered ? Color.accentColor.opacity(0.25) : Color.clear), lineWidth: 0.5)
            )
            .contentShape(Rectangle())
            .scaleEffect(hovered && !configuration.isPressed ? 1.05 : (configuration.isPressed ? 0.97 : 1))
            .onHover { h in withAnimation(.easeInOut(duration: 0.15)) { hovered = h } }
    }
}

struct ToolbarHoverButton: View {
    let title: String
    let systemImage: String
    let action: () -> Void
    @State private var hovered = false

    var body: some View {
        Button(action: action) {
            Image(systemName: systemImage)
                .font(.system(size: 13))
                .frame(width: 28, height: 28)
                .background(hovered ? Color.accentColor.opacity(0.12) : Color.clear,
                            in: RoundedRectangle(cornerRadius: 6, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 6, style: .continuous)
                        .stroke(hovered ? Color.accentColor.opacity(0.25) : Color.clear, lineWidth: 0.5)
                )
                .contentShape(Rectangle())
                .scaleEffect(hovered ? 1.05 : 1)
        }
        .buttonStyle(.plain)
        .help(title)
        .accessibilityLabel(title)
        .onHover { h in withAnimation(.easeInOut(duration: 0.15)) { hovered = h } }
    }
}

struct ToolbarHoverButtonLabel: View {
    let systemImage: String
    let title: String
    @State private var hovered = false

    var body: some View {
        Image(systemName: systemImage)
            .font(.system(size: 13))
            .frame(width: 28, height: 28)
            .background(hovered ? Color.accentColor.opacity(0.12) : Color.clear,
                        in: RoundedRectangle(cornerRadius: 6, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 6, style: .continuous)
                    .stroke(hovered ? Color.accentColor.opacity(0.25) : Color.clear, lineWidth: 0.5)
            )
            .scaleEffect(hovered ? 1.05 : 1)
            .help(title)
            .onHover { h in withAnimation(.easeInOut(duration: 0.15)) { hovered = h } }
    }
}

struct HoverableToolbarToggle: View {
    @Binding var isOn: Bool
    let onTitle: String
    let offTitle: String
    let onImage: String
    let offImage: String
    var onChange: (() -> Void)?
    @State private var hovered = false

    var body: some View {
        Button { isOn.toggle() } label: {
            Image(systemName: isOn ? onImage : offImage)
                .font(.system(size: 13))
                .foregroundStyle(isOn ? Color.accentColor : .primary)
                .frame(width: 28, height: 28)
                .background(
                    RoundedRectangle(cornerRadius: 6, style: .continuous)
                        .fill(isOn ? Color.accentColor.opacity(0.15) : (hovered ? Color.accentColor.opacity(0.08) : Color.clear))
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 6, style: .continuous)
                        .stroke(isOn ? Color.accentColor.opacity(0.3) : (hovered ? Color.accentColor.opacity(0.2) : Color.clear), lineWidth: 0.5)
                )
                .scaleEffect(hovered ? 1.05 : 1)
        }
        .buttonStyle(.plain)
        .help(isOn ? onTitle : offTitle)
        .onHover { h in withAnimation(.easeInOut(duration: 0.15)) { hovered = h } }
        .onChange(of: isOn) { _, _ in onChange?() }
    }
}

// MARK: - 标签胶囊共用组件（A4 hover + U3 视觉统一）

struct HoverableTagCapsule<Content: View>: View {
    let bgColor: Color
    let selected: Bool
    @ViewBuilder let content: () -> Content
    let onClick: () -> Void
    @State private var hovered = false

    var body: some View {
        Button(action: onClick) {
            content()
                .padding(.horizontal, 8)
                .padding(.vertical, 3)
                .tagCapsuleStyle(selected ? .selected : .normal, accent: bgColor)
                .scaleEffect(hovered ? 1.05 : 1)
        }
        .buttonStyle(.plain)
        .onHover { h in withAnimation(.easeInOut(duration: 0.12)) { hovered = h } }
    }
}
