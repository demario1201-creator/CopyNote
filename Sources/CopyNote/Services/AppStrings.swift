import Foundation

extension Notification.Name {
    static let languageChanged = Notification.Name("CopyNote.languageChanged")
}

/// 语言偏好：持久化到 UserDefaults，支持即时切换
@Observable
final class LanguageManager {
    static let shared = LanguageManager()

    /// "system" = 跟随系统；"zh" = 简体中文；"en" = English
    var preference: String {
        didSet {
            guard oldValue != preference else { return }
            UserDefaults.standard.set(preference, forKey: "copynote.language")
            NotificationCenter.default.post(name: .languageChanged, object: nil)
        }
    }

    private init() {
        self.preference = UserDefaults.standard.string(forKey: "copynote.language") ?? "system"
    }

    var isChinese: Bool {
        switch preference {
        case "zh": return true
        case "en": return false
        default:
            return Locale.current.language.languageCode?.identifier == "zh"
        }
    }
}

/// 简易 i18n：基于 LanguageManager 动态切换中文/英文。
/// SwiftPM 可执行程序无 .lproj bundle，用程序化计算属性替代，确保切语言即时生效。
enum AppStrings {
    private static var isChinese: Bool { LanguageManager.shared.isChinese }

    // MARK: - App / Menu
    enum App {
        static let name = "CopyNote"
        static var showMainWindow: String { tr("显示主窗口", "Show Main Window") }
        static var hideToMiniBar: String { tr("隐藏为悬浮条", "Hide as Mini Bar") }
        static var importJSON: String { tr("导入便签 JSON", "Import Notes JSON") }
        static var exportAll: String { tr("导出全部便签", "Export All Notes") }
        static var exportSingle: String { tr("导出此便签", "Export This Note") }
        static var addTag: String { tr("添加标签", "Add Tag") }
        static var removeTag: String { tr("移除标签", "Remove Tag") }
        static var quit: String { tr("退出 CopyNote", "Quit CopyNote") }
        static var settings: String { tr("设置…", "Settings…") }
        static var hotkeySettings: String { tr("快捷键设置…", "Hotkey Settings…") }
        static var checkForUpdates: String { tr("检查更新…", "Check for Updates…") }
        static var importFailedTitle: String { tr("导入失败", "Import Failed") }
        static var importFailedMsg: String { tr("无法解析所选文件，请确认是 CopyNote 导出的 JSON 格式。", "Could not parse the selected file. Please ensure it's a valid CopyNote JSON export.") }
        static var importFileUnreadable: String { tr("无法读取文件", "Could not read file") }
        static var exportFailedTitle: String { tr("导出失败", "Export Failed") }
        static var exportFailedMsg: String { tr("写入文件失败，请检查目标位置权限。", "Failed to write file. Please check the destination permissions.") }
        static var importSuccess: String { tr("成功导入 %d 条便签", "Successfully imported %d notes") }
    }

    // MARK: - Storage / Recovery
    enum Storage {
        static var loadFailedTitle: String { tr("便签数据读取异常", "Failed to Load Notes Data") }
        static var loadFailedMessage: String { tr("检测到 notes.json 损坏，原文件已保留为：%@。\n你可以在「设置 → 自动备份」中恢复历史备份。", "Detected corrupted notes.json. The original file has been preserved as: %@.\nYou can restore from a snapshot in Settings → Auto Backup.") }
        static var openBackupSettings: String { tr("打开备份设置", "Open Backup Settings") }
        static var dismiss: String { tr("知道了", "OK") }
    }

    // MARK: - Toolbar
    enum Toolbar {
        static var newNote: String { tr("新建便签", "New Note") }
        static var importExport: String { tr("导入/导出便签 JSON", "Import/Export Notes JSON") }
        static var sort: String { tr("排序：单击切换 / 长按展开", "Sort: Click to cycle / Long press for menu") }
        static var compact: String { tr("紧凑显示", "Compact View") }
        static var expanded: String { tr("展开显示", "Expanded View") }
        static var groupByTag: String { tr("按标签分组视图", "Group by Tag") }
        static var ungroup: String { tr("取消分组（扁平列表）", "Ungroup (Flat List)") }
        static var pinWindow: String { tr("窗口置顶", "Pin Window on Top") }
        static var unpinWindow: String { tr("取消置顶", "Unpin Window") }
        static var hideMini: String { tr("隐藏为悬浮条", "Hide as Mini Bar") }
        static var clipboardHistory: String { tr("复制历史", "Clipboard History") }
    }

    // MARK: - Note Actions
    enum NoteAction {
        static var edit: String { tr("编辑", "Edit") }
        static var delete: String { tr("删除", "Delete") }
        static var duplicate: String { tr("复制副本", "Duplicate") }
        static var copyContent: String { tr("复制内容", "Copy Content") }
        static var favorite: String { tr("收藏", "Favorite") }
        static var unfavorite: String { tr("取消收藏", "Unfavorite") }
        static var lock: String { tr("锁定便签", "Lock Note") }
        static var unlock: String { tr("解除锁定", "Unlock Note") }
    }

    // MARK: - Empty State
    enum Empty {
        static var noNotes: String { tr("还没有便签", "No notes yet") }
        static var noMatch: String { tr("无匹配结果", "No matching results") }
        static var createHint: String { tr("点击下方按钮创建你的第一条便签，或使用快捷键随时呼出。", "Click below to create your first note, or use the hotkey anytime.") }
    }

    // MARK: - Search
    enum Search {
        static var placeholder: String { tr("搜索便签…", "Search notes…") }
    }

    // MARK: - Editor
    enum Editor {
        static var title: String { tr("编辑便签", "Edit Note") }
        static var titlePlaceholder: String { tr("便签标题…", "Note title…") }
        static var contentPlaceholder: String { tr("写点什么…", "Write something…") }
        static var contentHint: String { tr("开始书写内容…支持换行，Markdown 可选。", "Start writing… Supports line breaks, optional Markdown.") }
        static var preview: String { tr("预览", "Preview") }
        static var edit: String { tr("编辑", "Edit") }
        static var done: String { tr("保存", "Save") }
        static var cancel: String { tr("取消", "Cancel") }
        static var tags: String { tr("标签", "Tags") }
        static var tagPlaceholder: String { tr("输入标签名…", "Enter tag name…") }
        static var tagInputHint: String { tr("添加标签，回车确认", "Add tag, press Enter to confirm") }
        static var frequentlyUsed: String { tr("常用标签", "Frequently Used") }
        static var frequentlyUsedShort: String { tr("常用:", "Frequent:") }
        static var wordCount: String { tr("字", "words") }
        static var charCount: String { tr("字符", "chars") }
    }

    // MARK: - MiniBar
    enum MiniBar {
        static var noNotes: String { tr("还没有便签", "No notes yet") }
        static var createFirst: String { tr("主窗口新建第一条吧", "Create your first note in the main window") }
        static var copied: String { tr("已复制", "Copied") }
        static var copy: String { tr("复制", "Copy") }
        static var untitled: String { tr("无标题", "Untitled") }
        static var emptyContent: String { tr("（内容为空）", "(Empty)") }
    }

    // MARK: - Clipboard History
    enum History {
        static var title: String { tr("复制历史（最多 30 条）", "Clipboard History (max 30)") }
        static var empty: String { tr("复制历史是空的", "Clipboard history is empty") }
        static var emptyHint: String { tr("在主窗口或迷你条复制一次便签内容即可入史", "Copy note content from the main window or mini bar to add to history") }
        static var clear: String { tr("清空", "Clear") }
        static var refresh: String { tr("刷新", "Refresh") }
        static var recopy: String { tr("复制", "Recopy") }
        static var copied: String { tr("已复制", "Copied") }
        static var emptyNote: String { tr("（无标题便签）", "(Untitled note)") }
        static var emptyContent: String { tr("（内容为空）", "(Empty)") }
        static var recopyHint: String { tr("再次复制这条内容 ⌘ 点击列表任意处也可复制", "Recopy this content ⌘ Click anywhere in the list to copy") }
        static var yesterday: String { tr("昨天", "Yesterday") }
        static var daysAgo: String { tr("天前", "days ago") }
    }

    // MARK: - Hotkey Settings
    enum Hotkey {
        static var title: String { tr("快捷键设置", "Hotkey Settings") }
        static var recording: String { tr("按下快捷键…", "Press key combination…") }
        static var record: String { tr("录制", "Record") }
        static var stop: String { tr("停止", "Stop") }
        static var reset: String { tr("重置", "Reset") }
        static var resetAll: String { tr("全部重置", "Reset All") }
        static var conflict: String { tr("冲突！", "Conflict!") }
        static var conflictWith: String { tr("与「", "Conflicts with \"") }
        static var close: String { tr("关闭", "Close") }
        static var global: String { tr("全局", "Global") }
        static var inApp: String { tr("应用内", "In-App") }
        static var toggleWindow: String { tr("切换主窗口/悬浮条", "Toggle Main/Mini Window") }
        static var newNote: String { tr("新建便签", "New Note") }
        static var edit: String { tr("编辑便签", "Edit Note") }
        static var duplicate: String { tr("复制副本", "Duplicate Note") }
        static var copyContent: String { tr("复制便签内容", "Copy Note Content") }
        static var deleteNote: String { tr("删除便签", "Delete Note") }
        static var history: String { tr("打开复制历史", "Open Clipboard History") }
    }

    // MARK: - Delete Confirm
    enum Delete {
        static var lockedTitle: String { tr("删除已锁定的便签", "Delete Locked Note") }
        static var lockedMessage: String { tr("已锁定，确定要删除吗？此操作不可撤销。", "is locked. Are you sure you want to delete it? This cannot be undone.") }
        static var confirm: String { tr("删除", "Delete") }
        static var cancel: String { tr("取消", "Cancel") }
    }

    // MARK: - Settings Panel
    enum Settings {
        static var title: String { tr("设置", "Settings") }
        static var general: String { tr("常规", "General") }
        static var hotkey: String { tr("快捷键", "Hotkeys") }
        static var language: String { tr("语言", "Language") }
        static var backup: String { tr("自动备份", "Auto Backup") }
        static var about: String { tr("关于", "About") }
        static var launchAtLogin: String { tr("开机自动启动", "Launch at Login") }
        static var launchAtLoginDesc: String { tr("登录 macOS 后自动在后台运行 CopyNote，随时呼出取用。", "Automatically start CopyNote when you log in to macOS.") }
        static var launchAtLoginApprovalHint: String { tr("需要在「系统设置 → 通用 → 登录项」中允许 CopyNote。", "Approval required in System Settings → General → Login Items.") }
        static var openLoginItems: String { tr("打开登录项设置", "Open Login Items") }
        static var launchAtLoginError: String { tr("设置开机自启失败：%@（请确保从 Applications 中的 .app 启动）", "Failed to update Launch at Login: %@ (ensure CopyNote.app is launched from Applications)") }
        static var hideDockIcon: String { tr("仅菜单栏运行（隐藏 Dock 图标）", "Menu Bar Only (Hide Dock Icon)") }
        static var hideDockIconDesc: String { tr("隐藏 Dock 栏图标，保持桌面清爽；可通过菜单栏图标或全局快捷键随时唤出。", "Hide the Dock icon for a cleaner desktop; access anytime via the menu bar icon or global hotkey.") }
        static var autoHideAfterQuickCopy: String { tr("回车快拷后自动收起", "Auto-Hide After Quick Copy") }
        static var autoHideAfterQuickCopyDesc: String { tr("在搜索或列表中按回车复制后，自动收起主窗口回到迷你悬浮条。", "Automatically collapse to the mini bar after pressing Enter to copy.") }
        static var persistClipboardHistory: String { tr("本地保存复制历史", "Persist Clipboard History") }
        static var persistClipboardHistoryDesc: String { tr("重启应用后保留最近 30 条复制记录；关闭将立即清除本地历史文件。", "Keep the last 30 copied items across restarts; turning off clears the local history file immediately.") }
        static var systemDefault: String { tr("跟随系统", "System Default") }
        static var chinese: String { tr("简体中文", "简体中文") }
        static var english: String { tr("English", "English") }
        static var languageHint: String { tr("切换后立即生效，无需重启", "Takes effect immediately, no restart needed") }
        static var backupLocation: String { tr("备份位置", "Backup Location") }
        static var openInFinder: String { tr("在访达中打开", "Open in Finder") }
        static var backupNow: String { tr("立即备份", "Backup Now") }
        static var backupList: String { tr("备份记录", "Backup Files") }
        static var noBackups: String { tr("暂无备份文件", "No backup files yet") }
        static var autoBackupDesc: String { tr("每次保存便签时自动备份当天数据，保留最近 7 天。", "Auto-backups today's data on every save, keeps the last 7 days.") }
        static var restartApp: String { tr("重启应用", "Restart App") }
        static var quitApp: String { tr("退出应用", "Quit App") }
        static var restartConfirm: String { tr("确定要重启 CopyNote 吗？", "Restart CopyNote?") }
        static var quitConfirm: String { tr("确定要退出 CopyNote 吗？", "Quit CopyNote?") }
        static var version: String { tr("版本", "Version") }
        static var appDesc: String { tr("轻量级 macOS 便签管理工具", "Lightweight macOS sticky notes manager") }
        static var fileSize: String { tr("大小", "Size") }
        static var date: String { tr("日期", "Date") }
        static var name: String { tr("文件名", "Name") }
        static var restore: String { tr("恢复", "Restore") }
        static var restoreConfirm: String { tr("确定要恢复此备份吗？当前数据将被替换。", "Restore this backup? Current data will be replaced.") }
        static var deleteBackup: String { tr("删除", "Delete") }
    }

    // MARK: - Grouped View
    enum Group {
        static var uncategorized: String { tr("未分类", "Uncategorized") }
        static var all: String { tr("全部", "All") }
    }

    // MARK: - Sort Orders
    enum Sort {
        static var updatedDesc: String { tr("最近更新", "Recent Updates") }
        static var updatedAsc: String { tr("最早更新", "Oldest Updates") }
        static var createdDesc: String { tr("最近创建", "Recent Creates") }
        static var createdAsc: String { tr("最早创建", "Oldest Creates") }
        static var titleAsc: String { tr("标题 A→Z", "Title A→Z") }
        static var titleDesc: String { tr("标题 Z→A", "Title Z→A") }
    }

    // MARK: - Backup
    enum Backup {
        static var backupCreated: String { tr("自动备份已创建", "Auto backup created") }
    }

    // MARK: - Accessibility
    enum A11y {
        static var noteRow: String { tr("便签", "Note") }
        static var noteRowHint: String { tr("单击复制内容", "Click to copy content") }
        static var searchField: String { tr("搜索便签", "Search notes") }
        static var swatchCopy: String { tr("复制", "Copy") }
        static var dragBar: String { tr("拖动吸附到边缘", "Drag to snap to edge") }
    }

    // MARK: - Color Themes
    enum ColorTheme {
        static var `default`: String { tr("默认", "Default") }
        static var yellow: String { tr("柠檬黄", "Lemon") }
        static var green: String { tr("薄荷绿", "Mint") }
        static var blue: String { tr("晴空蓝", "Sky") }
        static var pink: String { tr("樱花粉", "Blossom") }
        static var orange: String { tr("南瓜橙", "Amber") }
        static var purple: String { tr("薰衣紫", "Lavender") }
    }

    // MARK: - Update Checker
    enum Update {
        static var checkButton: String { tr("检查更新", "Check for Updates") }
        static var checking: String { tr("正在检查更新…", "Checking for updates…") }
        static var upToDate: String { tr("当前已是最新版本", "You're up to date") }
        static var availableTitle: String { tr("发现新版本 %@", "New version %@ available") }
        static var downloadUpdate: String { tr("下载更新", "Download Update") }
        static var viewRelease: String { tr("查看发布页", "View Release") }
        static var retry: String { tr("重试", "Retry") }
        static var rateLimited: String { tr("GitHub 请求过于频繁，请稍后再试。", "GitHub rate limit reached. Please try again later.") }
        static var httpError: String { tr("服务器返回异常状态（HTTP %d）", "Server returned an unexpected status (HTTP %d)") }
        static var parseError: String { tr("无法解析版本信息，请稍后再试。", "Could not parse release metadata.") }
        static var networkError: String { tr("检查更新失败：%@", "Update check failed: %@") }
    }

    // MARK: - Helper

    /// 中/英二选一
    private static func tr(_ zh: String, _ en: String) -> String {
        isChinese ? zh : en
    }
}

/// 为 SortOrder 提供本地化 rawValue 的扩展
extension NoteStore.SortOrder {
    var localizedName: String {
        switch self {
        case .updatedDesc: return AppStrings.Sort.updatedDesc
        case .updatedAsc:  return AppStrings.Sort.updatedAsc
        case .createdDesc: return AppStrings.Sort.createdDesc
        case .createdAsc:  return AppStrings.Sort.createdAsc
        case .titleAsc:    return AppStrings.Sort.titleAsc
        case .titleDesc:   return AppStrings.Sort.titleDesc
        }
    }
}
