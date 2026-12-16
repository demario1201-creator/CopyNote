import XCTest
@testable import CopyNote

final class NoteStoreTests: XCTestCase {
    private var tempDir: URL!

    override func setUpWithError() throws {
        try super.setUpWithError()
        tempDir = FileManager.default.temporaryDirectory
            .appendingPathComponent("CopyNoteTests-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: tempDir, withIntermediateDirectories: true)
    }

    override func tearDownWithError() throws {
        if let tempDir {
            try? FileManager.default.removeItem(at: tempDir)
        }
        try super.tearDownWithError()
    }

    func testAddUpdateDeleteAndReloadPersistence() {
        let store = NoteStore(storageDirectory: tempDir)
        let added = store.add(Note(title: "命令", content: "ssh root@host", tags: ["ops"]))
        XCTAssertEqual(store.notes.count, 1)

        var edited = added
        edited.content = "ssh admin@host"
        store.update(edited)

        // 新建实例从同目录重新加载，验证持久化生效
        let reloaded = NoteStore(storageDirectory: tempDir)
        XCTAssertEqual(reloaded.notes.count, 1)
        XCTAssertEqual(reloaded.notes.first?.content, "ssh admin@host")
        XCTAssertEqual(reloaded.notes.first?.tags, ["ops"])

        reloaded.delete(edited)
        let afterDelete = NoteStore(storageDirectory: tempDir)
        XCTAssertTrue(afterDelete.notes.isEmpty)
    }

    func testPinnedAlwaysSortedFirstAndSortOrderPersists() {
        let store = NoteStore(storageDirectory: tempDir)
        let older = Note(title: "Alpha", content: "1", createdAt: Date(timeIntervalSince1970: 100), updatedAt: Date(timeIntervalSince1970: 100))
        let newer = Note(title: "Beta", content: "2", createdAt: Date(timeIntervalSince1970: 200), updatedAt: Date(timeIntervalSince1970: 200))
        store.add(older)
        store.add(newer)

        store.setSortOrder(.titleDesc)
        XCTAssertEqual(store.notes.map(\.title), ["Beta", "Alpha"])

        // 置顶 Alpha 后，即使 titleDesc 排序下也必须位于首位
        store.togglePinned(older)
        XCTAssertEqual(store.notes.first?.id, older.id)

        let reloaded = NoteStore(storageDirectory: tempDir)
        XCTAssertEqual(reloaded.sortOrder, .titleDesc)
        XCTAssertEqual(reloaded.notes.first?.id, older.id)
    }

    func testMultiKeywordSearchAndTagFrequency() {
        let store = NoteStore(storageDirectory: tempDir)
        store.add(Note(title: "Nginx 配置", content: "proxy_pass localhost", tags: ["ops", "web"]))
        store.add(Note(title: "SQL 查询", content: "SELECT * FROM users", tags: ["ops", "db"]))

        XCTAssertEqual(store.search("nginx PROXY_PASS").count, 1)
        XCTAssertEqual(store.search("ops db").count, 1)
        XCTAssertEqual(store.search("nginx db").count, 0)
        XCTAssertEqual(store.allTags.first, "ops")

        // 删改标签后，缓存 allTags 应即时更新
        if let first = store.notes.first(where: { $0.tags.contains("web") }) {
            store.removeTag("web", from: first)
            XCTAssertFalse(store.allTags.contains("web"))
            store.addTag("prod", to: first)
            XCTAssertTrue(store.allTags.contains("prod"))
        }
    }

    func testCorruptedJSONIsPreservedInsteadOfOverwritten() throws {
        let notesFile = tempDir.appendingPathComponent("notes.json")
        let brokenPayload = "{ invalid json !!"
        try brokenPayload.write(to: notesFile, atomically: true, encoding: .utf8)

        let store = NoteStore(storageDirectory: tempDir)
        XCTAssertTrue(store.notes.isEmpty)
        XCTAssertNotNil(store.lastErrorMessage)
        let preserved = try XCTUnwrap(store.corruptedBackupURL)
        XCTAssertTrue(FileManager.default.fileExists(atPath: preserved.path))
        XCTAssertEqual(try String(contentsOf: preserved, encoding: .utf8), brokenPayload)

        // 后续新增保存不会覆盖已保留的损坏文件
        store.add(Note(title: "新便签", content: "ok"))
        XCTAssertEqual(try String(contentsOf: preserved, encoding: .utf8), brokenPayload)
    }

    func testAutoBackupCleanupPreservesManualBackups() throws {
        let store = NoteStore(storageDirectory: tempDir)
        store.add(Note(title: "测试", content: "hello"))

        let oldAuto = store.backupDirectoryURL.appendingPathComponent("notes-20200101.json")
        let oldManual = store.backupDirectoryURL.appendingPathComponent("notes-manual-20200101-120000.json")
        try "[]".write(to: oldAuto, atomically: true, encoding: .utf8)
        try "[]".write(to: oldManual, atomically: true, encoding: .utf8)

        // 把两个文件的修改时间都设为 30 天前
        let oldDate = Date().addingTimeInterval(-30 * 24 * 3600)
        try FileManager.default.setAttributes([.modificationDate: oldDate], ofItemAtPath: oldAuto.path)
        try FileManager.default.setAttributes([.modificationDate: oldDate], ofItemAtPath: oldManual.path)

        store.performDailyBackup(now: Date())

        XCTAssertFalse(FileManager.default.fileExists(atPath: oldAuto.path), "超过 7 天的自动备份应被清理")
        XCTAssertTrue(FileManager.default.fileExists(atPath: oldManual.path), "手动备份不应被自动清理误删")
    }

    func testImportBatchDeduplicatesExistingAndIncoming() {
        let store = NoteStore(storageDirectory: tempDir)
        let existing = store.add(Note(title: "已有", content: "1"))

        let duplicateIncomingID = UUID()
        let incoming = [
            existing,
            Note(id: duplicateIncomingID, title: "导入1", content: "a"),
            Note(id: duplicateIncomingID, title: "导入1重复", content: "b"),
            Note(title: "导入2", content: "c")
        ]

        let importedCount = store.importBatch(incoming)
        XCTAssertEqual(importedCount, 2)
        XCTAssertEqual(store.notes.count, 3)

        let reloaded = NoteStore(storageDirectory: tempDir)
        XCTAssertEqual(reloaded.notes.count, 3)
    }

    func testLegacyNoteDecodingDefaultsOptionalFields() throws {
        let legacyJSON = #"[{"title":"旧数据","content":"正文"}]"#
        let data = try XCTUnwrap(legacyJSON.data(using: .utf8))
        let notes = try JSONDecoder().decode([Note].self, from: data)
        XCTAssertEqual(notes.count, 1)
        XCTAssertEqual(notes[0].title, "旧数据")
        XCTAssertEqual(notes[0].tags, [])
        XCTAssertEqual(notes[0].colorHex, "")
        XCTAssertFalse(notes[0].isPinned)
        XCTAssertFalse(notes[0].isLocked)
    }
}
