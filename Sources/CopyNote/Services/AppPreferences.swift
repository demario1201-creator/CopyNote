import AppKit
import Foundation
import Observation
import ServiceManagement

/// 应用级常规偏好：隐藏 Dock 图标、开机自启动、键盘快拷自动收起、复制历史持久化。
@Observable
final class AppPreferences {
    static let shared = AppPreferences()

    private enum Keys {
        static let hideDockIcon = "copynote.hideDockIcon"
        static let autoHideAfterQuickCopy = "copynote.autoHideAfterQuickCopy"
        static let persistClipboardHistory = "copynote.persistClipboardHistory"
    }

    private let defaults: UserDefaults

    /// 是否隐藏 Dock 图标（true → .accessory 仅菜单栏常驻；false → .regular 常规应用）
    var hideDockIcon: Bool {
        didSet {
            guard oldValue != hideDockIcon else { return }
            defaults.set(hideDockIcon, forKey: Keys.hideDockIcon)
        }
    }

    /// 键盘回车快速复制后自动收起为迷你悬浮条（默认开启）
    var autoHideAfterQuickCopy: Bool {
        didSet {
            guard oldValue != autoHideAfterQuickCopy else { return }
            defaults.set(autoHideAfterQuickCopy, forKey: Keys.autoHideAfterQuickCopy)
        }
    }

    /// 是否将复制历史持久化到本地 JSON（默认开启；关闭时同步清除磁盘历史文件）
    var persistClipboardHistory: Bool {
        didSet {
            guard oldValue != persistClipboardHistory else { return }
            defaults.set(persistClipboardHistory, forKey: Keys.persistClipboardHistory)
        }
    }

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        self.hideDockIcon = defaults.bool(forKey: Keys.hideDockIcon)
        if defaults.object(forKey: Keys.autoHideAfterQuickCopy) != nil {
            self.autoHideAfterQuickCopy = defaults.bool(forKey: Keys.autoHideAfterQuickCopy)
        } else {
            self.autoHideAfterQuickCopy = true
        }
        if defaults.object(forKey: Keys.persistClipboardHistory) != nil {
            self.persistClipboardHistory = defaults.bool(forKey: Keys.persistClipboardHistory)
        } else {
            self.persistClipboardHistory = true
        }
    }

    /// 计算当前应使用的 NSApplication 激活策略
    var desiredActivationPolicy: NSApplication.ActivationPolicy {
        hideDockIcon ? .accessory : .regular
    }

    /// 将当前 Dock 显示偏好应用到正在运行的 NSApplication。
    /// 切换为 .accessory 时，macOS 可能让当前窗口失去前台焦点，故按需重新置前。
    @MainActor
    func applyActivationPolicy(keepFrontWindow: NSWindow? = nil) {
        guard let app = NSApp else { return }
        app.setActivationPolicy(desiredActivationPolicy)
        if let window = keepFrontWindow, window.isVisible {
            DispatchQueue.main.async {
                app.activate(ignoringOtherApps: true)
                window.makeKeyAndOrderFront(nil)
            }
        }
    }

    // MARK: - 开机自启动（macOS 13+ SMAppService）

    var launchAtLoginStatus: SMAppService.Status {
        SMAppService.mainApp.status
    }

    var isLaunchAtLoginEnabled: Bool {
        launchAtLoginStatus == .enabled
    }

    var launchAtLoginRequiresApproval: Bool {
        launchAtLoginStatus == .requiresApproval
    }

    func setLaunchAtLogin(_ enabled: Bool) throws {
        if enabled {
            try SMAppService.mainApp.register()
        } else {
            try SMAppService.mainApp.unregister()
        }
    }

    func openSystemLoginItemsSettings() {
        SMAppService.openSystemSettingsLoginItems()
    }
}
