import AppKit
import SwiftUI

/// 应用代理：激活策略、窗口协调器、屏幕变化重排。
final class AppDelegate: NSObject, NSApplicationDelegate {
    static weak var shared: AppDelegate?

    let store = NoteStore()
    lazy var coordinator = WindowCoordinator(store: store)

    /// 设置窗口（NSWindow hosting SwiftUI SettingsView）
    private var settingsWindow: NSWindow?
    private let settingsRouter = SettingsRouter()

    override init() {
        super.init()
        AppDelegate.shared = self
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        AppPreferences.shared.applyActivationPolicy()
        NSApp.activate(ignoringOtherApps: true)

        // 设置 Dock / Finder 自定义 App 图标
        NSApp.applicationIconImage = AppIconFactory.makeAppIcon()

        coordinator.setupWindows()

        NotificationCenter.default.addObserver(
            self, selector: #selector(screensChanged),
            name: NSApplication.didChangeScreenParametersNotification, object: nil
        )

        // 注册 ⌥⌘N 全局热键：切换主窗口 / 迷你悬浮条
        HotKeyManager.shared.registerToggleKey { [weak self] in
            self?.coordinator.toggleExpand()
        }

        // 快捷键配置变更后重新注册全局热键
        NotificationCenter.default.addObserver(
            self, selector: #selector(hotkeyConfigChanged),
            name: .hotkeyConfigChanged, object: nil
        )

        // 语言切换后同步更新 AppKit 窗口标题
        NotificationCenter.default.addObserver(
            self, selector: #selector(languageChanged),
            name: .languageChanged, object: nil
        )

        // 若启动加载 notes.json 时发现损坏，弹窗提醒并指引恢复备份
        if let corruptedURL = store.corruptedBackupURL {
            DispatchQueue.main.async { [weak self] in
                self?.presentCorruptedDataAlert(backupFileName: corruptedURL.lastPathComponent)
            }
        }
    }

    func applicationWillTerminate(_ notification: Notification) {
        HotKeyManager.shared.unregister()
    }

    @objc private func hotkeyConfigChanged() {
        // 重新注册全局热键（使用新的配置）
        HotKeyManager.shared.registerToggleKey { [weak self] in
            self?.coordinator.toggleExpand()
        }
    }

    @objc private func languageChanged() {
        DispatchQueue.main.async { [weak self] in
            self?.settingsWindow?.title = AppStrings.Settings.title
        }
    }

    @MainActor
    private func presentCorruptedDataAlert(backupFileName: String) {
        let alert = NSAlert()
        alert.messageText = AppStrings.Storage.loadFailedTitle
        alert.informativeText = String(format: AppStrings.Storage.loadFailedMessage, backupFileName)
        alert.alertStyle = .warning
        alert.addButton(withTitle: AppStrings.Storage.openBackupSettings)
        alert.addButton(withTitle: AppStrings.Storage.dismiss)
        let response = alert.runModal()
        store.clearCorruptedBackupNotice()
        if response == .alertFirstButtonReturn {
            showSettings(tab: .backup)
        }
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        false
    }

    @objc private func screensChanged() {
        coordinator.reflowOnScreenChange()
    }

    // MARK: - 设置窗口

    /// 打开设置窗口（如果已关闭则创建，如果已打开则置前并切换到目标 Tab）
    func showSettings(tab: SettingsTab = .general, checkUpdates: Bool = false) {
        DispatchQueue.main.async { [weak self] in
            self?.showSettingsWindow(tab: tab, checkUpdates: checkUpdates)
        }
    }

    @MainActor
    private func showSettingsWindow(tab: SettingsTab = .general, checkUpdates: Bool = false) {
        settingsRouter.selectedTab = tab

        if let window = settingsWindow, window.isVisible {
            window.title = AppStrings.Settings.title
            window.makeKeyAndOrderFront(nil)
            NSApp.activate(ignoringOtherApps: true)
            if checkUpdates {
                UpdateChecker.shared.checkForUpdates()
            }
            return
        }

        let settingsView = AnyView(
            SettingsView()
                .environment(store)
                .environment(settingsRouter)
        )

        let hostingController = NSHostingController(rootView: settingsView)

        let window = NSWindow(contentViewController: hostingController)
        window.title = AppStrings.Settings.title
        window.styleMask = [.titled, .closable, .miniaturizable]
        window.setContentSize(NSSize(width: 580, height: 540))
        window.center()
        window.isReleasedWhenClosed = false
        window.titlebarAppearsTransparent = false

        self.settingsWindow = window
        window.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
        if checkUpdates {
            UpdateChecker.shared.checkForUpdates()
        }
    }
}
