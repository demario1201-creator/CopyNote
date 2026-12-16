import AppKit
import SwiftUI

/// 列表键盘上下导航的纯逻辑计算（独立抽出便于单元测试）。
enum NoteListNavigator {
    static func nextSelection(current: Note.ID?, orderedIDs: [Note.ID], delta: Int) -> Note.ID? {
        guard !orderedIDs.isEmpty else { return nil }
        guard let current, let idx = orderedIDs.firstIndex(of: current) else {
            return delta >= 0 ? orderedIDs.first : orderedIDs.last
        }
        let target = max(0, min(orderedIDs.count - 1, idx + delta))
        return orderedIDs[target]
    }
}

/// F5 + P2 键盘流快捷键桥接：
/// - 响应主窗口应用内自定义快捷键（⌘E / ⌘D / ⌘↵ / ⌫ / ⌘⇧V / ⌘N）
/// - 支持 Spotlight 式键盘闭环：↑/↓ 选条、Return 快速复制并收起、Esc 清空搜索或收起
/// - 自动放行模态 Sheet 与中文/日文/韩文 IME 组字态事件，不抢输入法回车
struct WindowShortcutBridge: NSViewRepresentable {
    let onEdit: () -> Void
    let onDuplicate: () -> Void
    let onCopyContent: () -> Void
    let onDelete: () -> Void
    let onToggleHistory: () -> Void
    let onNewNote: () -> Void
    let onMoveSelection: (Int) -> Void
    let onQuickCopy: () -> Bool
    let onEscape: () -> Bool
    let hasSearchText: () -> Bool

    final class Coordinator {
        var parent: WindowShortcutBridge
        var monitor: Any?

        init(parent: WindowShortcutBridge) {
            self.parent = parent
        }

        deinit {
            if let monitor {
                NSEvent.removeMonitor(monitor)
            }
        }
    }

    func makeCoordinator() -> Coordinator {
        Coordinator(parent: self)
    }

    func makeNSView(context: Context) -> NSView {
        let view = NSView()
        let coordinator = context.coordinator
        DispatchQueue.main.async {
            guard coordinator.monitor == nil else { return }
            coordinator.monitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak view, weak coordinator] event in
                guard let view, let coordinator,
                      let window = view.window, window.isKeyWindow else { return event }

                // 正在展示编辑器等模态 Sheet 时，完全放行事件给 Sheet
                if !window.sheets.isEmpty || window.attachedSheet != nil {
                    return event
                }

                // 中文 / 日文 / 韩文输入法正在组字时，放行给 IME 选词确认
                if let textInput = window.firstResponder as? NSTextInputClient,
                   textInput.hasMarkedText() {
                    return event
                }

                let modifiers = event.modifierFlags.intersection([.command, .option, .control, .shift])
                let p = coordinator.parent

                // 无修饰键的 Spotlight 键盘流（搜索框聚焦或列表聚焦均可触发）
                if modifiers.isEmpty {
                    switch event.keyCode {
                    case 125: // ↓
                        p.onMoveSelection(1)
                        return nil
                    case 126: // ↑
                        p.onMoveSelection(-1)
                        return nil
                    case 36, 76: // Return / Keypad Enter
                        if p.onQuickCopy() { return nil }
                    case 53: // Esc
                        if p.onEscape() { return nil }
                    default:
                        break
                    }
                }

                // 检查当前焦点是否在文本输入控件中
                let isEditingText: Bool
                if let responder = window.firstResponder {
                    if let tv = responder as? NSTextView {
                        isEditingText = tv.isEditable
                    } else if responder is NSTextField {
                        isEditingText = true
                    } else {
                        isEditingText = false
                    }
                } else {
                    isEditingText = false
                }

                // 文本编辑中：放行其余输入按键（如退格、字母等）
                if isEditingText { return event }

                // 搜索框有文字时：⌫（deleteNote）放行，避免误删便签
                if p.hasSearchText() && event.keyCode == 51 {
                    return event
                }

                let config = HotkeyConfigStore.shared
                for action in HotkeyAction.allCases where !action.isGlobal {
                    let binding = config.binding(for: action)
                    if event.keyCode == UInt16(binding.keyCode)
                        && modifiers == binding.modifiers.intersection([.command, .option, .control, .shift]) {
                        switch action {
                        case .edit:        p.onEdit()
                        case .duplicate:   p.onDuplicate()
                        case .copyContent: p.onCopyContent()
                        case .deleteNote:  p.onDelete()
                        case .history:     p.onToggleHistory()
                        case .newNote:     p.onNewNote()
                        default: break
                        }
                        return nil
                    }
                }
                return event
            }
        }
        return view
    }

    func updateNSView(_ nsView: NSView, context: Context) {
        context.coordinator.parent = self
    }

    static func dismantleNSView(_ nsView: NSView, coordinator: Coordinator) {
        if let monitor = coordinator.monitor {
            NSEvent.removeMonitor(monitor)
            coordinator.monitor = nil
        }
    }
}
