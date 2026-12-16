import AppKit
import XCTest
@testable import CopyNote

final class AppPreferencesAndClipboardTests: XCTestCase {
    private var suiteName: String!
    private var defaults: UserDefaults!

    override func setUpWithError() throws {
        try super.setUpWithError()
        suiteName = "com.vividz.CopyNote.prefsTests.\(UUID().uuidString)"
        defaults = UserDefaults(suiteName: suiteName)
    }

    override func tearDownWithError() throws {
        if let suiteName {
            defaults?.removePersistentDomain(forName: suiteName)
        }
        try super.tearDownWithError()
    }

    func testHideDockIconPreferencePersistsAndMapsActivationPolicy() {
        let prefs = AppPreferences(defaults: defaults)
        XCTAssertFalse(prefs.hideDockIcon)
        XCTAssertEqual(prefs.desiredActivationPolicy, .regular)

        prefs.hideDockIcon = true
        XCTAssertEqual(prefs.desiredActivationPolicy, .accessory)

        let reloaded = AppPreferences(defaults: defaults)
        XCTAssertTrue(reloaded.hideDockIcon)
        XCTAssertEqual(reloaded.desiredActivationPolicy, .accessory)
    }

    func testQuickCopyAndHistoryPersistenceDefaultsAndOverrides() {
        let prefs = AppPreferences(defaults: defaults)
        XCTAssertTrue(prefs.autoHideAfterQuickCopy)
        XCTAssertTrue(prefs.persistClipboardHistory)

        prefs.autoHideAfterQuickCopy = false
        prefs.persistClipboardHistory = false

        let reloaded = AppPreferences(defaults: defaults)
        XCTAssertFalse(reloaded.autoHideAfterQuickCopy)
        XCTAssertFalse(reloaded.persistClipboardHistory)
    }

    func testNoteListNavigatorSelectionBounds() {
        let a = UUID(), b = UUID(), c = UUID()
        let ids = [a, b, c]

        XCTAssertNil(NoteListNavigator.nextSelection(current: nil, orderedIDs: [], delta: 1))
        XCTAssertEqual(NoteListNavigator.nextSelection(current: nil, orderedIDs: ids, delta: 1), a)
        XCTAssertEqual(NoteListNavigator.nextSelection(current: nil, orderedIDs: ids, delta: -1), c)
        XCTAssertEqual(NoteListNavigator.nextSelection(current: a, orderedIDs: ids, delta: 1), b)
        XCTAssertEqual(NoteListNavigator.nextSelection(current: a, orderedIDs: ids, delta: -1), a)
        XCTAssertEqual(NoteListNavigator.nextSelection(current: c, orderedIDs: ids, delta: 1), c)

        // 当前选中被搜索过滤掉后，按 ↓ 应回到首项
        let stale = UUID()
        XCTAssertEqual(NoteListNavigator.nextSelection(current: stale, orderedIDs: ids, delta: 1), a)
    }

    @MainActor
    func testClipboardHistoryPersistsAndClearsFileWhenDisabled() throws {
        let tempDir = FileManager.default.temporaryDirectory
            .appendingPathComponent("CopyNoteHistoryTests-\(UUID().uuidString)", isDirectory: true)
        defer { try? FileManager.default.removeItem(at: tempDir) }
        let fileURL = tempDir.appendingPathComponent("clipboard-history.json")

        let history = ClipboardHistoryStore(maxCount: 30, storageFileURL: fileURL, persistEnabled: true)
        history.push(noteTitle: "命令", contentSnapshot: "ls -la")
        XCTAssertTrue(FileManager.default.fileExists(atPath: fileURL.path))

        let reloaded = ClipboardHistoryStore(maxCount: 30, storageFileURL: fileURL, persistEnabled: true)
        XCTAssertEqual(reloaded.items.count, 1)
        XCTAssertEqual(reloaded.items.first?.contentSnapshot, "ls -la")

        // 关闭持久化应立即清除磁盘历史文件，避免敏感内容残留
        reloaded.setPersistenceEnabled(false)
        XCTAssertFalse(FileManager.default.fileExists(atPath: fileURL.path))
    }

    @MainActor
    func testClipboardHistoryDeduplicatesAndCapsMaxCount() {
        let history = ClipboardHistoryStore(maxCount: 3)
        let noteA = UUID()

        history.push(noteID: noteA, noteTitle: "", contentSnapshot: "alpha")
        history.push(noteID: nil, noteTitle: "", contentSnapshot: "beta")
        // 相同 noteID + 相同内容应合并并提到最前，且补全非空标题
        history.push(noteID: noteA, noteTitle: "标题A", contentSnapshot: "alpha")

        XCTAssertEqual(history.items.count, 2)
        XCTAssertEqual(history.items.first?.contentSnapshot, "alpha")
        XCTAssertEqual(history.items.first?.noteTitle, "标题A")

        // 空文本忽略
        history.push(contentSnapshot: "")
        XCTAssertEqual(history.items.count, 2)

        // 超过 maxCount 截断尾部旧项
        history.push(contentSnapshot: "gamma")
        history.push(contentSnapshot: "delta")
        XCTAssertEqual(history.items.map(\.contentSnapshot), ["delta", "gamma", "alpha"])

        history.removeAll()
        XCTAssertTrue(history.items.isEmpty)
    }
}
