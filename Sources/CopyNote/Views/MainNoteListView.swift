import SwiftUI
import AppKit

/// 主窗口根视图：工具栏 + 搜索与标签筛选 + 扁平/分组便签列表。
/// F3：星标/锁定；F5：选择 + 键盘快捷键（⌘E 编辑 / ⌫ 删除 / ⌘D 复制 / ⌘↵ 复制内容）。
/// F4：复制历史（工具栏 Popover）；F6：分组视图（按首个标签 DisclosureGroup + 未分类）。
/// A6：紧凑↔展开切换动画（withAnimation + asymmetric row transition）。
struct MainNoteListView: View {
    @Environment(NoteStore.self) private var store
    @State private var searchText = ""
    @State private var editingNote = Note(title: "", content: "")
    @State private var isEditing = false
    @State private var isNewNote = false
    @State private var isPinned: Bool
    @State private var selectedTag: String? = nil
    @FocusState private var isSearchFocused: Bool

    // A6：compact/full 过渡（持久化到 AppStorage，切换加动画）
    @State private var isCompact = false
    @AppStorage("copynote.isCompact") private var isCompactPersisted = false

    // F5：选中的便签 ID（支持键盘操作）
    @State private var selection: Note.ID?

    // 新增/编辑保存后，滚动定位到该便签（「最早更新」升序下新便签沉底，需自动滚到可见）
    @State private var pendingScrollID: Note.ID?

    // F4：复制历史 Popover 开关
    @State private var showHistory = false

    // F6：分组视图开关（按标签分组 + 未分类）
    @State private var isGrouped = false
    @AppStorage("copynote.isGrouped") private var isGroupedPersisted = false
    @State private var collapsedGroups: Set<String> = []
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var onSetPin: (Bool) -> Void
    var onHide: () -> Void

    init(initialPinned: Bool = false,
         onSetPin: @escaping (Bool) -> Void,
         onHide: @escaping () -> Void) {
        _isPinned = State(initialValue: initialPinned)
        self.onSetPin = onSetPin
        self.onHide = onHide
    }

    // MARK: - 显示数据

    private var displayed: [Note] {
        let base = store.filter(byTag: selectedTag)
        let terms = searchText.split(whereSeparator: { $0.isWhitespace }).map(String.init)
        guard !terms.isEmpty else { return base }
        return base.filter { note in
            terms.allSatisfy { term in
                note.title.localizedCaseInsensitiveContains(term)
                    || note.content.localizedCaseInsensitiveContains(term)
                    || note.tags.contains { $0.localizedCaseInsensitiveContains(term) }
            }
        }
    }

    // MARK: - F6 分组数据

    private struct NoteTagGroup: Identifiable, Hashable {
        var id: String { key }
        let key: String       // 标签名；"" 表示未分类
        let title: String     // 展示名
        let notes: [Note]
    }

    private var groups: [NoteTagGroup] {
        let grouped = Dictionary(grouping: displayed) { note -> String in
            note.tags.first ?? ""
        }
        var result: [NoteTagGroup] = []
        for tag in store.allTags {
            guard let notes = grouped[tag], !notes.isEmpty else { continue }
            result.append(NoteTagGroup(key: tag, title: "#\(tag)", notes: notes))
        }
        if let uncategorized = grouped[""], !uncategorized.isEmpty {
            result.append(NoteTagGroup(key: "", title: AppStrings.Group.uncategorized, notes: uncategorized))
        }
        return result
    }

    private var selectedNote: Note? {
        guard let id = selection else { return nil }
        return store.notes.first { $0.id == id }
    }

    private var tagAllBgColor: Color {
        selectedTag == nil
            ? Color(nsColor: NSColor.controlAccentColor)
            : Color(nsColor: NSColor.systemGray)
    }

    // MARK: - Root

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            MainToolbarView(showHistory: $showHistory,
                            isGrouped: $isGrouped,
                            isCompact: $isCompact,
                            isPinned: $isPinned,
                            onNewNote: newNote,
                            onSetPin: onSetPin,
                            onHide: onHide)
            searchHeaderSection
            Divider().opacity(0.35)
            if displayed.isEmpty {
                emptyState
            } else if isGrouped {
                groupedContentView
            } else {
                listContentView
            }
        }
        .frame(minWidth: 400, minHeight: 400)
        .background(.ultraThinMaterial)
        .sheet(isPresented: $isEditing) {
            NoteEditorView(note: $editingNote, isNewNote: isNewNote) { saved in
                selection = saved.id
                pendingScrollID = saved.id
            }
        }
        .onAppear {
            isCompact = isCompactPersisted
            isGrouped = isGroupedPersisted
        }
        .onChange(of: isCompact) { _, newValue in
            withAnimation(.easeInOut(duration: 0.25)) { isCompactPersisted = newValue }
        }
        .onChange(of: isGrouped) { _, newValue in
            withAnimation(.easeInOut(duration: 0.25)) { isGroupedPersisted = newValue }
        }
        .onReceive(NotificationCenter.default.publisher(for: .mainWindowDidExpand)) { _ in
            guard !isEditing else { return }
            DispatchQueue.main.async {
                isSearchFocused = true
            }
        }
        .background(
            WindowShortcutBridge(onEdit: keyEditSelected,
                                 onDuplicate: keyDuplicateSelected,
                                 onCopyContent: { _ = keyCopySelectedContent() },
                                 onDelete: { _ = keyDeleteSelected() },
                                 onToggleHistory: { withAnimation(.easeInOut(duration: 0.2)) { showHistory.toggle() } },
                                 onNewNote: { newNote() },
                                 onMoveSelection: moveSelection(delta:),
                                 onQuickCopy: quickCopyAndMaybeHide,
                                 onEscape: handleEscape,
                                 hasSearchText: { !searchText.isEmpty })
                .frame(width: 0, height: 0)
        )
    }

    // MARK: - 搜索与标签栏

    /// 搜索框 + 标签筛选固定在工具栏下方，避免随列表/空态切换重建而丢失焦点
    private var searchHeaderSection: some View {
        VStack(alignment: .leading, spacing: 6) {
            SearchBar(text: $searchText, isFocused: $isSearchFocused)
            if !store.allTags.isEmpty { tagFilterBar }
        }
        .padding(.horizontal, 10)
        .padding(.top, 8)
        .padding(.bottom, 4)
    }

    private var tagFilterBar: some View {
        let accent = Color(nsColor: NSColor.controlAccentColor)
        return ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 6) {
                HoverableTagCapsule(bgColor: tagAllBgColor, selected: selectedTag == nil) {
                    Label(AppStrings.Group.all, systemImage: "line.3.horizontal.decrease.circle")
                        .font(.caption.weight(.medium))
                } onClick: {
                    withAnimation(.easeInOut(duration: 0.2)) { selectedTag = nil }
                }
                ForEach(store.allTags, id: \.self) { tag in
                    HoverableTagCapsule(bgColor: accent, selected: selectedTag == tag) {
                        Text("#\(tag)")
                            .font(.caption.weight(.medium))
                    } onClick: {
                        withAnimation(.easeInOut(duration: 0.2)) {
                            selectedTag = (selectedTag == tag) ? nil : tag
                        }
                    }
                }
            }
        }
    }

    // MARK: - 扁平列表与分组列表（ScrollView + LazyVStack，无系统蓝条冲突与阴影裁切）

    private var listContentView: some View {
        ScrollViewReader { proxy in
            ScrollView {
                LazyVStack(spacing: isCompact ? 4 : 7) {
                    ForEach(displayed, id: \.id, content: rowContent)
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 8)
            }
            .onChange(of: pendingScrollID) { _, newID in
                scrollToPending(proxy: proxy, id: newID)
            }
            .onChange(of: isEditing) { _, editing in
                guard !editing else { return }
                scrollToPending(proxy: proxy, id: pendingScrollID)
            }
        }
    }

    private var groupedContentView: some View {
        ScrollViewReader { proxy in
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 10) {
                    ForEach(groups) { g in
                        let isCollapsed = collapsedGroups.contains(g.key)
                        VStack(alignment: .leading, spacing: isCompact ? 4 : 6) {
                            Button {
                                withAnimation(reduceMotion ? .easeInOut(duration: 0.15) : .spring(response: 0.28, dampingFraction: 0.84)) {
                                    if isCollapsed {
                                        collapsedGroups.remove(g.key)
                                    } else {
                                        collapsedGroups.insert(g.key)
                                    }
                                }
                            } label: {
                                HStack(spacing: 6) {
                                    Image(systemName: "chevron.right")
                                        .font(.system(size: 9.5, weight: .semibold))
                                        .foregroundStyle(.secondary)
                                        .rotationEffect(.degrees(isCollapsed ? 0 : 90))
                                        .frame(width: 12)
                                    if g.key.isEmpty {
                                        Label(AppStrings.Group.uncategorized, systemImage: "tray")
                                            .font(.system(size: 12, weight: .semibold))
                                    } else {
                                        Label {
                                            Text(g.title)
                                                .font(.system(size: 12, weight: .semibold))
                                        } icon: {
                                            Image(systemName: "number")
                                                .foregroundStyle(Color(nsColor: NSColor.controlAccentColor))
                                        }
                                    }
                                    Text("\(g.notes.count)")
                                        .font(.system(size: 10.5, weight: .semibold))
                                        .monospacedDigit()
                                        .foregroundStyle(.secondary)
                                        .padding(.horizontal, 6)
                                        .padding(.vertical, 1)
                                        .background(Capsule().fill(Color.primary.opacity(0.06)))
                                    Spacer()
                                    let pinCount = g.notes.filter(\.isPinned).count
                                    if pinCount > 0 {
                                        HStack(spacing: 2) {
                                            Image(systemName: "star.fill")
                                                .font(.system(size: 8.5, weight: .semibold))
                                                .foregroundStyle(.orange)
                                            Text("\(pinCount)")
                                                .font(.system(size: 10))
                                                .monospacedDigit()
                                                .foregroundStyle(.tertiary)
                                        }
                                    }
                                }
                                .padding(.horizontal, 4)
                                .padding(.vertical, 3)
                                .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)

                            if !isCollapsed {
                                VStack(spacing: isCompact ? 4 : 6) {
                                    ForEach(g.notes, id: \.id, content: rowContent)
                                }
                                .transition(.opacity)
                            }
                        }
                    }
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 8)
            }
            .onChange(of: pendingScrollID) { _, newID in
                scrollToPending(proxy: proxy, id: newID)
            }
            .onChange(of: isEditing) { _, editing in
                guard !editing else { return }
                scrollToPending(proxy: proxy, id: pendingScrollID)
            }
        }
    }

    private func scrollToPending(proxy: ScrollViewProxy, id: Note.ID?) {
        guard let id else { return }
        DispatchQueue.main.async {
            withAnimation(reduceMotion ? .easeInOut(duration: 0.12) : .easeInOut(duration: 0.22)) {
                proxy.scrollTo(id, anchor: .center)
            }
        }
        pendingScrollID = nil
    }

    @ViewBuilder
    private func rowContent(_ note: Note) -> some View {
        NoteRowView(note: note,
                    compact: isCompact,
                    isSelected: selection == note.id,
                    onSelect: { selection = note.id },
                    onEdit: { edit(note) },
                    onRequestDelete: { requestDelete(note) },
                    onTogglePinned: { store.togglePinned(note) },
                    onToggleLocked: { store.toggleLocked(note) })
            .contextMenu { rowContextMenu(note) }
            .id(note.id)
            .transition(rowTransition)
    }

    private var rowTransition: AnyTransition {
        if reduceMotion { return .opacity }
        return .asymmetric(
            insertion:
                .scale(scale: 0.96).combined(with: .opacity)
                .combined(with: .move(edge: .top))
                .animation(.spring(response: 0.32, dampingFraction: 0.84)),
            removal:
                .opacity
                .combined(with: .move(edge: .leading))
                .animation(.easeInOut(duration: 0.2))
        )
    }

    // MARK: - 右键菜单

    @ViewBuilder
    private func rowContextMenu(_ note: Note) -> some View {
        Section {
            Button(AppStrings.NoteAction.edit) { edit(note) }
            Button { _ = requestDelete(note) } label: {
                Label(note.isLocked ? "\(AppStrings.NoteAction.delete)🔒" : AppStrings.NoteAction.delete,
                      systemImage: note.isLocked ? "trash.slash" : "trash")
            }
            Button { store.duplicate(note) } label: {
                Label(AppStrings.NoteAction.duplicate, systemImage: "plus.square.on.square")
            }
            Button { copyContent(note) } label: {
                Label(AppStrings.NoteAction.copyContent, systemImage: "doc.on.doc")
            }
        }
        Divider()
        Section {
            Button { store.togglePinned(note) } label: {
                Label(note.isPinned ? AppStrings.NoteAction.unfavorite : AppStrings.NoteAction.favorite,
                      systemImage: note.isPinned ? "star.fill" : "star")
            }
            Button { store.toggleLocked(note) } label: {
                Label(note.isLocked ? AppStrings.NoteAction.unlock : AppStrings.NoteAction.lock,
                      systemImage: note.isLocked ? "lock.open" : "lock.fill")
            }
        }
        Divider()
        Section {
            Button { ImportExportService.exportSingle(note) } label: {
                Label(AppStrings.App.exportSingle, systemImage: "square.and.arrow.up")
            }
            Menu(AppStrings.App.addTag) {
                ForEach(store.allTags, id: \.self) { tag in
                    Button(tag) { withAnimation { store.addTag(tag, to: note) } }
                        .disabled(note.tags.contains(tag))
                }
            }
            Menu(AppStrings.App.removeTag) {
                ForEach(note.tags, id: \.self) { tag in
                    Button(tag) { withAnimation { store.removeTag(tag, from: note) } }
                }
            }
            .disabled(note.tags.isEmpty)
        }
    }

    // MARK: - F5 键盘处理

    private func keyEditSelected() {
        guard let n = selectedNote else { return }
        edit(n)
    }

    private func keyDuplicateSelected() {
        guard let n = selectedNote else { return }
        let copy = store.duplicate(n)
        selection = copy.id
    }

    private func keyCopySelectedContent() -> KeyPress.Result {
        guard let n = selectedNote else { return .ignored }
        copyContent(n)
        return .handled
    }

    private func keyDeleteSelected() -> KeyPress.Result {
        guard let n = selectedNote else { return .ignored }
        _ = requestDelete(n)
        return .handled
    }

    private func copyContent(_ note: Note) {
        let text = note.content.isEmpty ? note.title : note.content
        ClipboardService.copy(text, noteID: note.id, noteTitle: note.title)
        selection = note.id
    }

    /// 键盘流：按 ↑/↓ 在当前可见结果中移动选中项并滚动到可视区
    private func moveSelection(delta: Int) {
        let ids = displayed.map(\.id)
        guard let next = NoteListNavigator.nextSelection(current: selection, orderedIDs: ids, delta: delta) else { return }
        selection = next
        pendingScrollID = next
    }

    /// 键盘流：按 Return 快速复制当前选中项（或命中的首条），并在开启自动收起时退回悬浮条
    private func quickCopyAndMaybeHide() -> Bool {
        let target: Note?
        if let selected = selectedNote, displayed.contains(where: { $0.id == selected.id }) {
            target = selected
        } else {
            target = displayed.first
        }
        guard let note = target else { return false }
        copyContent(note)
        if AppPreferences.shared.autoHideAfterQuickCopy {
            searchText = ""
            onHide()
        }
        return true
    }

    /// 键盘流：按 Esc 依次关闭复制历史 → 清空搜索框 → 收起为悬浮条
    private func handleEscape() -> Bool {
        if showHistory {
            withAnimation(.easeInOut(duration: 0.2)) { showHistory = false }
            return true
        }
        if !searchText.isEmpty {
            searchText = ""
            return true
        }
        onHide()
        return true
    }

    @discardableResult
    private func requestDelete(_ note: Note) -> Bool {
        if note.isLocked {
            let alert = NSAlert()
            alert.messageText = AppStrings.Delete.lockedTitle
            alert.informativeText = "「\(note.title.isEmpty ? AppStrings.MiniBar.untitled : note.title)」\(AppStrings.Delete.lockedMessage)"
            alert.alertStyle = .warning
            alert.addButton(withTitle: AppStrings.Delete.confirm)
            alert.addButton(withTitle: AppStrings.Delete.cancel)
            if let window = NSApp.keyWindow {
                alert.beginSheetModal(for: window) { resp in
                    if resp == .alertFirstButtonReturn {
                        withAnimation(.easeInOut(duration: 0.25)) { store.delete(note) }
                        if selection == note.id { selection = nil }
                    }
                }
                return true
            } else {
                if alert.runModal() == .alertFirstButtonReturn {
                    withAnimation(.easeInOut(duration: 0.25)) { store.delete(note) }
                    if selection == note.id { selection = nil }
                    return true
                }
                return false
            }
        } else {
            withAnimation(.easeInOut(duration: 0.25)) { store.delete(note) }
            if selection == note.id { selection = nil }
            return true
        }
    }

    // MARK: - 空状态（U6 插画）

    private var emptyState: some View {
        VStack(spacing: 18) {
            emptyStateIllustration
            VStack(spacing: 6) {
                Text(searchText.isEmpty ? AppStrings.Empty.noNotes : AppStrings.Empty.noMatch)
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(.secondary)
                if searchText.isEmpty {
                    Text(AppStrings.Empty.createHint)
                        .font(.system(size: 11))
                        .foregroundStyle(.tertiary)
                        .multilineTextAlignment(.center)
                }
            }
            if searchText.isEmpty {
                Button { newNote() } label: {
                    Label(AppStrings.Toolbar.newNote, systemImage: "plus.circle.fill")
                        .font(.system(size: 13, weight: .semibold))
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.large)
            }
        }
        .padding(.horizontal, 24)
        .padding(.vertical, 24)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var emptyStateIllustration: some View {
        ZStack {
            Circle()
                .fill(
                    RadialGradient(
                        colors: [Color.accentColor.opacity(0.12), Color.clear],
                        center: .center,
                        startRadius: 8,
                        endRadius: 80
                    )
                )
                .frame(width: 160, height: 160)

            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .fill(Color.accentColor.opacity(0.08))
                .frame(width: 72, height: 82)
                .rotationEffect(.degrees(-10))
                .offset(x: -28, y: 10)

            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .fill(Color.accentColor.opacity(0.14))
                .frame(width: 72, height: 82)
                .rotationEffect(.degrees(6))
                .offset(x: 24, y: 14)

            VStack(spacing: 4) {
                RoundedRectangle(cornerRadius: 2)
                    .fill(Color.accentColor.opacity(0.3))
                    .frame(width: 36, height: 4)
                RoundedRectangle(cornerRadius: 2)
                    .fill(Color.primary.opacity(0.12))
                    .frame(width: 48, height: 3)
                RoundedRectangle(cornerRadius: 2)
                    .fill(Color.primary.opacity(0.10))
                    .frame(width: 40, height: 3)
                RoundedRectangle(cornerRadius: 2)
                    .fill(Color.primary.opacity(0.08))
                    .frame(width: 44, height: 3)
            }
            .frame(width: 64, height: 76)
            .padding(8)
            .background(
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .fill(Color(nsColor: .controlBackgroundColor))
                    .shadow(color: .black.opacity(0.1), radius: 6, y: 3)
            )

            ZStack {
                Circle()
                    .fill(Color.accentColor)
                    .frame(width: 30, height: 30)
                    .shadow(color: Color.accentColor.opacity(0.4), radius: 4, y: 2)
                Image(systemName: "plus")
                    .font(.system(size: 14, weight: .bold))
                    .foregroundStyle(.white)
            }
            .offset(x: 32, y: -32)

            Circle()
                .fill(Color.yellow.opacity(0.6))
                .frame(width: 10, height: 10)
                .offset(x: -52, y: -28)
            Circle()
                .fill(Color.green.opacity(0.5))
                .frame(width: 7, height: 7)
                .offset(x: 50, y: 40)
            Circle()
                .fill(Color.purple.opacity(0.4))
                .frame(width: 8, height: 8)
                .offset(x: -45, y: 45)
        }
        .frame(width: 140, height: 140)
        .contentShape(Rectangle())
        .onTapGesture {
            if searchText.isEmpty { newNote() }
        }
    }

    // MARK: - 便签操作

    private func newNote() {
        editingNote = Note(title: "", content: "")
        isNewNote = true
        isEditing = true
    }

    private func edit(_ note: Note) {
        editingNote = note
        isNewNote = false
        isEditing = true
    }
}
