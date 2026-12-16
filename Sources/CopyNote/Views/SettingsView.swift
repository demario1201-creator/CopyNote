import SwiftUI
import AppKit
import Observation

enum SettingsTab: Hashable {
    case general
    case hotkey
    case language
    case backup
    case about
}

@Observable
final class SettingsRouter {
    var selectedTab: SettingsTab = .general
}

/// 设置主面板：齿轮图标点击后打开
/// TabView：常规 / 快捷键 / 语言 / 自动备份 / 关于
struct SettingsView: View {
    @Environment(NoteStore.self) private var store
    @Environment(SettingsRouter.self) private var router
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        @Bindable var bindableRouter = router
        TabView(selection: $bindableRouter.selectedTab) {
            GeneralSettingsView()
                .tabItem {
                    Label(AppStrings.Settings.general, systemImage: "slider.horizontal.3")
                }
                .tag(SettingsTab.general)

            HotkeySettingsView()
                .tabItem {
                    Label(AppStrings.Settings.hotkey, systemImage: "keyboard")
                }
                .tag(SettingsTab.hotkey)

            LanguageSettingsView()
                .tabItem {
                    Label(AppStrings.Settings.language, systemImage: "globe")
                }
                .tag(SettingsTab.language)

            BackupSettingsView()
                .tabItem {
                    Label(AppStrings.Settings.backup, systemImage: "externaldrive.badge.checkmark")
                }
                .tag(SettingsTab.backup)

            AboutSettingsView()
                .tabItem {
                    Label(AppStrings.Settings.about, systemImage: "info.circle")
                }
                .tag(SettingsTab.about)
        }
        .frame(minWidth: 560, minHeight: 480)
    }
}

// MARK: - 常规设置（开机自启 / 仅菜单栏运行）

private struct GeneralSettingsView: View {
    @State private var prefs = AppPreferences.shared
    @State private var launchAtLoginOn = AppPreferences.shared.isLaunchAtLoginEnabled
    @State private var requiresApproval = AppPreferences.shared.launchAtLoginRequiresApproval
    @State private var loginError: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            HStack {
                Label(AppStrings.Settings.general, systemImage: "slider.horizontal.3")
                    .font(.system(size: 14, weight: .semibold))
                Spacer()
            }
            Divider()

            VStack(alignment: .leading, spacing: 14) {
                settingCard {
                    Toggle(isOn: Binding(
                        get: { launchAtLoginOn },
                        set: { toggleLaunchAtLogin($0) }
                    )) {
                        VStack(alignment: .leading, spacing: 3) {
                            Text(AppStrings.Settings.launchAtLogin)
                                .font(.system(size: 13, weight: .medium))
                            Text(AppStrings.Settings.launchAtLoginDesc)
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    }
                    .toggleStyle(.switch)

                    if requiresApproval {
                        HStack(spacing: 8) {
                            Image(systemName: "exclamationmark.triangle.fill")
                                .foregroundStyle(.orange)
                                .font(.system(size: 11))
                            Text(AppStrings.Settings.launchAtLoginApprovalHint)
                                .font(.caption)
                                .foregroundStyle(.secondary)
                            Spacer()
                            Button(AppStrings.Settings.openLoginItems) {
                                prefs.openSystemLoginItemsSettings()
                            }
                            .buttonStyle(.bordered)
                            .controlSize(.small)
                        }
                        .padding(.top, 6)
                    }

                    if let loginError {
                        Text(loginError)
                            .font(.caption)
                            .foregroundStyle(.red)
                            .padding(.top, 4)
                    }
                }

                settingCard {
                    Toggle(isOn: Binding(
                        get: { prefs.hideDockIcon },
                        set: { newValue in
                            prefs.hideDockIcon = newValue
                            prefs.applyActivationPolicy(keepFrontWindow: NSApp.keyWindow)
                        }
                    )) {
                        VStack(alignment: .leading, spacing: 3) {
                            Text(AppStrings.Settings.hideDockIcon)
                                .font(.system(size: 13, weight: .medium))
                            Text(AppStrings.Settings.hideDockIconDesc)
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    }
                    .toggleStyle(.switch)
                }

                settingCard {
                    Toggle(isOn: Binding(
                        get: { prefs.autoHideAfterQuickCopy },
                        set: { prefs.autoHideAfterQuickCopy = $0 }
                    )) {
                        VStack(alignment: .leading, spacing: 3) {
                            Text(AppStrings.Settings.autoHideAfterQuickCopy)
                                .font(.system(size: 13, weight: .medium))
                            Text(AppStrings.Settings.autoHideAfterQuickCopyDesc)
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    }
                    .toggleStyle(.switch)
                }

                settingCard {
                    Toggle(isOn: Binding(
                        get: { prefs.persistClipboardHistory },
                        set: { newValue in
                            prefs.persistClipboardHistory = newValue
                            ClipboardHistoryStore.shared.setPersistenceEnabled(newValue)
                        }
                    )) {
                        VStack(alignment: .leading, spacing: 3) {
                            Text(AppStrings.Settings.persistClipboardHistory)
                                .font(.system(size: 13, weight: .medium))
                            Text(AppStrings.Settings.persistClipboardHistoryDesc)
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    }
                    .toggleStyle(.switch)
                }
            }

            Spacer()
        }
        .padding(20)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .onAppear { refreshLoginItemState() }
    }

    @ViewBuilder
    private func settingCard<Content: View>(@ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            content()
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: 8)
                .fill(Color.primary.opacity(0.03))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 8)
                .stroke(Color.primary.opacity(0.08), lineWidth: 0.5)
        )
    }

    private func refreshLoginItemState() {
        launchAtLoginOn = prefs.isLaunchAtLoginEnabled
        requiresApproval = prefs.launchAtLoginRequiresApproval
    }

    private func toggleLaunchAtLogin(_ enabled: Bool) {
        loginError = nil
        do {
            try prefs.setLaunchAtLogin(enabled)
            refreshLoginItemState()
        } catch {
            refreshLoginItemState()
            loginError = String(format: AppStrings.Settings.launchAtLoginError, error.localizedDescription)
        }
    }
}

// MARK: - 语言切换设置

private struct LanguageSettingsView: View {
    @State private var lang = LanguageManager.shared

    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            header
            Divider()
            VStack(alignment: .leading, spacing: 12) {
                langOption("system", AppStrings.Settings.systemDefault, "gearshape")
                langOption("zh", AppStrings.Settings.chinese, "character")
                langOption("en", AppStrings.Settings.english, "e.square")
            }
            Spacer()
            HStack {
                Image(systemName: "info.circle")
                    .foregroundStyle(.secondary)
                Text(AppStrings.Settings.languageHint)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .padding(20)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }

    private var header: some View {
        HStack {
            Label(AppStrings.Settings.language, systemImage: "globe")
                .font(.system(size: 14, weight: .semibold))
            Spacer()
        }
    }

    private func langOption(_ key: String, _ title: String, _ icon: String) -> some View {
        Button {
            lang.preference = key
        } label: {
            HStack(spacing: 10) {
                Image(systemName: icon)
                    .font(.system(size: 14))
                    .frame(width: 20)
                    .foregroundStyle(lang.preference == key ? Color.accentColor : .secondary)
                Text(title)
                    .font(.system(size: 13, weight: .medium))
                Spacer()
                if lang.preference == key {
                    Image(systemName: "checkmark.circle.fill")
                        .foregroundStyle(Color.accentColor)
                }
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 10)
            .background(
                RoundedRectangle(cornerRadius: 8)
                    .fill(lang.preference == key ? Color.accentColor.opacity(0.08) : Color.clear)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 8)
                    .stroke(lang.preference == key ? Color.accentColor.opacity(0.3) : Color.primary.opacity(0.08),
                            lineWidth: 0.5)
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

// MARK: - 自动备份设置

private struct BackupSettingsView: View {
    @Environment(NoteStore.self) private var store
    @State private var backups: [(url: URL, date: Date, size: Int64)] = []
    @State private var manualBackupResult: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            header
            Divider()
            backupLocationSection
            Divider()
            backupListSection
            Spacer(minLength: 0)
        }
        .padding(0)
        .onAppear { refreshBackups() }
    }

    // MARK: Header

    private var header: some View {
        VStack(alignment: .leading, spacing: 4) {
            Label(AppStrings.Settings.backup, systemImage: "externaldrive.badge.checkmark")
                .font(.system(size: 14, weight: .semibold))
            Text(AppStrings.Settings.autoBackupDesc)
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 16)
    }

    // MARK: 备份位置

    private var backupLocationSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text(AppStrings.Settings.backupLocation)
                    .font(.system(size: 12, weight: .semibold))
                Spacer()
                Button { openInFinder() } label: {
                    Label(AppStrings.Settings.openInFinder, systemImage: "folder")
                        .font(.system(size: 11))
                }
                .buttonStyle(.bordered)
                .controlSize(.small)
            }
            Text(store.backupDirectoryURL.path)
                .font(.system(size: 10, design: .monospaced))
                .foregroundStyle(.tertiary)
                .lineLimit(2)
                .truncationMode(.middle)
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
                .background(
                    RoundedRectangle(cornerRadius: 6)
                        .fill(Color.primary.opacity(0.04))
                )
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 12)
    }

    // MARK: 备份列表

    private var backupListSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text(AppStrings.Settings.backupList)
                    .font(.system(size: 12, weight: .semibold))
                Spacer()
                Button { backupNow() } label: {
                    Label(AppStrings.Settings.backupNow, systemImage: "plus.circle")
                        .font(.system(size: 11))
                }
                .buttonStyle(.bordered)
                .controlSize(.small)
            }

            if backups.isEmpty {
                VStack(spacing: 8) {
                    Image(systemName: "tray")
                        .font(.system(size: 28))
                        .foregroundStyle(.tertiary)
                    Text(AppStrings.Settings.noBackups)
                        .font(.system(size: 12))
                        .foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 30)
            } else {
                ScrollView {
                    VStack(spacing: 0) {
                        ForEach(backups.indices, id: \.self) { idx in
                            backupRow(backups[idx])
                            if idx < backups.count - 1 {
                                Divider().padding(.leading, 12)
                            }
                        }
                    }
                }
                .frame(maxHeight: 220)
            }

            if let msg = manualBackupResult {
                Text(msg)
                    .font(.system(size: 10))
                    .foregroundStyle(.green)
                    .padding(.top, 4)
            }
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 12)
    }

    private func backupRow(_ item: (url: URL, date: Date, size: Int64)) -> some View {
        HStack(spacing: 10) {
            Image(systemName: "doc.text.fill")
                .font(.system(size: 11))
                .foregroundStyle(Color.accentColor.opacity(0.7))
                .frame(width: 18)

            VStack(alignment: .leading, spacing: 1) {
                Text(item.url.lastPathComponent)
                    .font(.system(size: 11, design: .monospaced))
                    .lineLimit(1)
                    .truncationMode(.middle)
                Text(formatDate(item.date))
                    .font(.system(size: 9))
                    .foregroundStyle(.tertiary)
            }

            Spacer()

            Text(formatSize(item.size))
                .font(.system(size: 10))
                .foregroundStyle(.secondary)
                .monospacedDigit()

            Button {
                restoreBackup(item.url)
            } label: {
                Image(systemName: "arrow.uturn.backward")
                    .font(.system(size: 10))
            }
            .buttonStyle(.bordered)
            .controlSize(.small)
            .help(AppStrings.Settings.restore)

            Button {
                deleteBackup(item.url)
            } label: {
                Image(systemName: "trash")
                    .font(.system(size: 10))
            }
            .buttonStyle(.bordered)
            .controlSize(.small)
            .help(AppStrings.Settings.deleteBackup)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 6)
        .contentShape(Rectangle())
        .onTapGesture { openInFinder() }
    }

    // MARK: Actions

    private func refreshBackups() {
        backups = store.backupFiles()
    }

    private func backupNow() {
        if store.createBackupNow() != nil {
            manualBackupResult = AppStrings.Backup.backupCreated
            refreshBackups()
            DispatchQueue.main.asyncAfter(deadline: .now() + 3) {
                withAnimation { manualBackupResult = nil }
            }
        }
    }

    private func openInFinder() {
        NSWorkspace.shared.activateFileViewerSelecting([store.backupDirectoryURL])
    }

    private func restoreBackup(_ url: URL) {
        let alert = NSAlert()
        alert.messageText = AppStrings.Settings.restore
        alert.informativeText = AppStrings.Settings.restoreConfirm
        alert.alertStyle = .warning
        alert.addButton(withTitle: AppStrings.Settings.restore)
        alert.addButton(withTitle: AppStrings.Delete.cancel)
        if let window = NSApp.keyWindow {
            alert.beginSheetModal(for: window) { resp in
                if resp == .alertFirstButtonReturn {
                    let decoder = JSONDecoder()
                    decoder.dateDecodingStrategy = .iso8601
                    if let data = try? Data(contentsOf: url),
                       let notes = try? decoder.decode([Note].self, from: data) {
                        store.replaceNotes(notes)
                        refreshBackups()
                    }
                }
            }
        }
    }

    private func deleteBackup(_ url: URL) {
        try? FileManager.default.removeItem(at: url)
        refreshBackups()
    }

    // MARK: Format

    private static let todayFmt: DateFormatter = {
        let f = DateFormatter()
        f.dateFormat = "HH:mm:ss"
        return f
    }()

    private static let yesterdayFmt: DateFormatter = {
        let f = DateFormatter()
        f.dateFormat = "HH:mm"
        return f
    }()

    private static let fullFmt: DateFormatter = {
        let f = DateFormatter()
        f.dateFormat = "yyyy-MM-dd HH:mm"
        return f
    }()

    private func formatDate(_ date: Date) -> String {
        let cal = Calendar.current
        if cal.isDateInToday(date) {
            return AppStrings.Settings.date + ": " + Self.todayFmt.string(from: date)
        }
        if cal.isDateInYesterday(date) {
            return AppStrings.History.yesterday + " \(Self.yesterdayFmt.string(from: date))"
        }
        Self.fullFmt.locale = LanguageManager.shared.isChinese
            ? Locale(identifier: "zh_CN") : Locale(identifier: "en_US")
        return Self.fullFmt.string(from: date)
    }

    private func formatSize(_ bytes: Int64) -> String {
        let b = Double(bytes)
        if b < 1024 { return "\(Int(b)) B" }
        if b < 1024 * 1024 { return String(format: "%.1f KB", b / 1024) }
        return String(format: "%.1f MB", b / (1024 * 1024))
    }
}

// MARK: - 关于

private struct AboutSettingsView: View {
    private let updater = UpdateChecker.shared

    var body: some View {
        ScrollView {
            VStack(spacing: 16) {
                // App 图标：新版图标自带 squircle 底板（PNG 透明背景）。
                Image(nsImage: AppIconFactory.makeAppIcon())
                    .resizable()
                    .scaledToFill()
                    .frame(width: 82, height: 82)
                    .clipShape(RoundedRectangle(cornerRadius: 19, style: .continuous))
                    .shadow(color: .black.opacity(0.15), radius: 6, y: 3)
                    .padding(.top, 18)

                VStack(spacing: 4) {
                    Text("CopyNote")
                        .font(.system(size: 20, weight: .bold))
                    Text(AppStrings.Settings.appDesc)
                        .font(.system(size: 12))
                        .foregroundStyle(.secondary)
                }

                HStack(spacing: 8) {
                    HStack(spacing: 4) {
                        Text(AppStrings.Settings.version)
                            .font(.system(size: 11))
                            .foregroundStyle(.tertiary)
                        Text(AppVersion.current)
                            .font(.system(size: 11, weight: .semibold, design: .monospaced))
                            .foregroundStyle(.secondary)
                    }
                    .padding(.horizontal, 12)
                    .padding(.vertical, 4)
                    .background(Capsule().fill(Color.primary.opacity(0.06)))

                    Button {
                        updater.checkForUpdates()
                    } label: {
                        Label(AppStrings.Update.checkButton, systemImage: "arrow.triangle.2.circlepath")
                            .font(.system(size: 11, weight: .medium))
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.small)
                    .disabled(updater.state == .checking)
                }

                updateStatusView

                VStack(spacing: 6) {
                    HStack(spacing: 4) {
                        Image(systemName: "swift")
                            .font(.system(size: 10))
                            .foregroundStyle(.orange)
                        Text("SwiftUI + AppKit · SwiftPM")
                            .font(.system(size: 10))
                            .foregroundStyle(.tertiary)
                    }
                    Text("© 2026 CopyNote · MIT License")
                        .font(.system(size: 9))
                        .foregroundStyle(.quaternary)
                }

                Divider()
                    .frame(width: 240)

                // 开发者信息
                VStack(spacing: 6) {
                    HStack(spacing: 5) {
                        Image(systemName: "person.crop.circle")
                            .font(.system(size: 11))
                            .foregroundStyle(.secondary)
                        Text("demario1201-creator")
                            .font(.system(size: 11, weight: .medium))
                            .foregroundStyle(.secondary)
                    }
                    HStack(spacing: 5) {
                        Image(systemName: "link")
                            .font(.system(size: 10))
                            .foregroundStyle(.tertiary)
                        Link("github.com/demario1201-creator/CopyNote",
                             destination: URL(string: "https://github.com/demario1201-creator/CopyNote")!)
                            .font(.system(size: 10))
                            .foregroundStyle(.tertiary)
                    }
                }

                Divider()
                    .frame(width: 200)

                // 重启 / 退出 按钮
                HStack(spacing: 12) {
                    Button { restartApp() } label: {
                        Label(AppStrings.Settings.restartApp, systemImage: "arrow.clockwise")
                            .font(.system(size: 12))
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.regular)

                    Button(role: .destructive) { quitApp() } label: {
                        Label(AppStrings.Settings.quitApp, systemImage: "power")
                            .font(.system(size: 12))
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.regular)
                }
                .padding(.bottom, 18)
            }
            .frame(maxWidth: .infinity)
            .padding(.horizontal, 24)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    @ViewBuilder
    private var updateStatusView: some View {
        switch updater.state {
        case .idle:
            EmptyView()

        case .checking:
            HStack(spacing: 8) {
                ProgressView()
                    .controlSize(.small)
                Text(AppStrings.Update.checking)
                    .font(.system(size: 11.5))
                    .foregroundStyle(.secondary)
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 8)
            .background(RoundedRectangle(cornerRadius: 8).fill(Color.primary.opacity(0.04)))

        case .upToDate(let current):
            HStack(spacing: 6) {
                Image(systemName: "checkmark.circle.fill")
                    .foregroundStyle(.green)
                    .font(.system(size: 12))
                Text("\(AppStrings.Update.upToDate) (v\(current))")
                    .font(.system(size: 11.5, weight: .medium))
                    .foregroundStyle(.secondary)
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 8)
            .background(RoundedRectangle(cornerRadius: 8).fill(Color.green.opacity(0.08)))
            .overlay(RoundedRectangle(cornerRadius: 8).stroke(Color.green.opacity(0.22), lineWidth: 0.6))

        case .updateAvailable(let release):
            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 6) {
                    Image(systemName: "sparkles")
                        .foregroundStyle(Color.accentColor)
                        .font(.system(size: 12, weight: .semibold))
                    Text(String(format: AppStrings.Update.availableTitle, release.tagName))
                        .font(.system(size: 12, weight: .semibold))
                    Spacer()
                }
                if !release.notes.isEmpty {
                    Text(release.notes)
                        .font(.system(size: 11))
                        .foregroundStyle(.secondary)
                        .lineLimit(4)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
                HStack(spacing: 8) {
                    Button {
                        NSWorkspace.shared.open(release.preferredDownloadURL)
                    } label: {
                        Label(AppStrings.Update.downloadUpdate, systemImage: "arrow.down.circle.fill")
                            .font(.system(size: 11, weight: .semibold))
                    }
                    .buttonStyle(.borderedProminent)
                    .controlSize(.small)

                    Button {
                        NSWorkspace.shared.open(release.releaseURL)
                    } label: {
                        Text(AppStrings.Update.viewRelease)
                            .font(.system(size: 11))
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.small)
                }
            }
            .padding(12)
            .frame(maxWidth: 420, alignment: .leading)
            .background(RoundedRectangle(cornerRadius: 10, style: .continuous).fill(Color.accentColor.opacity(0.08)))
            .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous).stroke(Color.accentColor.opacity(0.28), lineWidth: 0.7))

        case .failed(let message):
            HStack(spacing: 8) {
                Image(systemName: "exclamationmark.triangle.fill")
                    .foregroundStyle(.orange)
                    .font(.system(size: 11.5))
                Text(message)
                    .font(.system(size: 11))
                    .foregroundStyle(.secondary)
                    .lineLimit(2)
                Spacer(minLength: 4)
                Button(AppStrings.Update.retry) {
                    updater.checkForUpdates()
                }
                .buttonStyle(.bordered)
                .controlSize(.mini)
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
            .frame(maxWidth: 420)
            .background(RoundedRectangle(cornerRadius: 8).fill(Color.orange.opacity(0.08)))
            .overlay(RoundedRectangle(cornerRadius: 8).stroke(Color.orange.opacity(0.25), lineWidth: 0.6))
        }
    }

    private func restartApp() {
        let alert = NSAlert()
        alert.messageText = AppStrings.Settings.restartApp
        alert.informativeText = AppStrings.Settings.restartConfirm
        alert.addButton(withTitle: AppStrings.Settings.restartApp)
        alert.addButton(withTitle: AppStrings.Delete.cancel)
        if let window = NSApp.keyWindow {
            alert.beginSheetModal(for: window) { resp in
                if resp == .alertFirstButtonReturn {
                    let url = URL(fileURLWithPath: Bundle.main.bundlePath)
                    NSWorkspace.shared.openApplication(at: url, configuration: .init())
                    NSApp.terminate(nil)
                }
            }
        }
    }

    private func quitApp() {
        let alert = NSAlert()
        alert.messageText = AppStrings.Settings.quitApp
        alert.informativeText = AppStrings.Settings.quitConfirm
        alert.addButton(withTitle: AppStrings.Settings.quitApp)
        alert.addButton(withTitle: AppStrings.Delete.cancel)
        if let window = NSApp.keyWindow {
            alert.beginSheetModal(for: window) { resp in
                if resp == .alertFirstButtonReturn {
                    NSApp.terminate(nil)
                }
            }
        }
    }
}
