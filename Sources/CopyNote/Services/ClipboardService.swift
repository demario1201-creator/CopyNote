import Foundation
import AppKit
import OSLog

/// 一次复制事件的历史项：记录复制的是哪条便签（可选），以及当时复制了什么文本快照。
@MainActor
struct ClipboardHistoryItem: Identifiable, Codable, Hashable {
    var id: UUID = UUID()
    /// 对应便签 ID；如果来自 MiniBar 或以后「复制片段」可能为 nil
    var noteID: UUID?
    /// 当时的便签标题（纯展示）；MiniBar 可能没有就为空
    var noteTitle: String
    /// 复制时的实际内容文本快照（可重新复制）
    var contentSnapshot: String
    /// 复制发生时间
    var copiedAt: Date = .now

    init(id: UUID = UUID(), noteID: UUID? = nil, noteTitle: String = "", contentSnapshot: String, copiedAt: Date = .now) {
        self.id = id
        self.noteID = noteID
        self.noteTitle = noteTitle
        self.contentSnapshot = contentSnapshot
        self.copiedAt = copiedAt
    }
}

/// 复制历史（最多 30 条循环队列；新复制项自动顶到最前，重复合并，支持可选本地持久化）。
/// 单独 @Observable，SwiftUI 视图可直接观察 `items`。
@MainActor
@Observable final class ClipboardHistoryStore {
    private static let logger = Logger(subsystem: "com.vividz.CopyNote", category: "ClipboardHistory")

    static let shared = ClipboardHistoryStore(
        maxCount: 30,
        storageFileURL: ClipboardHistoryStore.defaultStorageFileURL(),
        persistEnabled: AppPreferences.shared.persistClipboardHistory
    )

    private(set) var items: [ClipboardHistoryItem] = []
    /// 最多保留多少条（循环覆盖）
    let maxCount: Int
    private let storageFileURL: URL?
    private(set) var persistEnabled: Bool

    init(maxCount: Int = 30, storageFileURL: URL? = nil, persistEnabled: Bool = false) {
        self.maxCount = maxCount
        self.storageFileURL = storageFileURL
        self.persistEnabled = persistEnabled
        if persistEnabled {
            load()
        }
    }

    static func defaultStorageFileURL() -> URL {
        let fm = FileManager.default
        let support = fm.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? URL(fileURLWithPath: NSTemporaryDirectory())
        let dir = support.appendingPathComponent("CopyNote", isDirectory: true)
        try? fm.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir.appendingPathComponent("clipboard-history.json")
    }

    /// 切换持久化开关：关闭时立即删除本地历史文件，开启时将当前内存历史落盘。
    func setPersistenceEnabled(_ enabled: Bool) {
        persistEnabled = enabled
        if enabled {
            save()
        } else {
            removePersistedFile()
        }
    }

    // MARK: - Persistence

    private func load() {
        guard let url = storageFileURL, FileManager.default.fileExists(atPath: url.path) else { return }
        do {
            let data = try Data(contentsOf: url)
            let decoder = JSONDecoder()
            decoder.dateDecodingStrategy = .iso8601
            let decoded = try decoder.decode([ClipboardHistoryItem].self, from: data)
            items = Array(decoded.prefix(maxCount))
        } catch {
            Self.logger.error("Failed to load clipboard history: \(error.localizedDescription, privacy: .public)")
        }
    }

    private func save() {
        guard persistEnabled, let url = storageFileURL else { return }
        do {
            let dir = url.deletingLastPathComponent()
            try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
            let encoder = JSONEncoder()
            encoder.dateEncodingStrategy = .iso8601
            encoder.outputFormatting = [.prettyPrinted]
            let data = try encoder.encode(items)
            try data.write(to: url, options: .atomic)
        } catch {
            Self.logger.error("Failed to save clipboard history: \(error.localizedDescription, privacy: .public)")
        }
    }

    private func removePersistedFile() {
        guard let url = storageFileURL, FileManager.default.fileExists(atPath: url.path) else { return }
        try? FileManager.default.removeItem(at: url)
    }

    // MARK: - Write

    /// 记录一次复制事件。
    /// - 同一 noteID 的最近项：如果内容完全一致 → 移到最前并更新时间
    /// - 无 noteID 但 contentSnapshot 相同且已在列表最近一条：只更新时间（避免刷栈）
    /// - 否则插入最前；超长则删掉末尾
    func push(noteID: UUID? = nil, noteTitle: String = "", contentSnapshot: String) {
        guard !contentSnapshot.isEmpty else { return }
        if let idx = items.firstIndex(where: { it in
            (noteID != nil && it.noteID == noteID && it.contentSnapshot == contentSnapshot) ||
            (noteID == nil && it.contentSnapshot == contentSnapshot && it.noteID == nil)
        }) {
            var moved = items.remove(at: idx)
            moved.copiedAt = .now
            if !noteTitle.isEmpty { moved.noteTitle = noteTitle }
            items.insert(moved, at: 0)
            save()
            return
        }
        let item = ClipboardHistoryItem(
            noteID: noteID, noteTitle: noteTitle, contentSnapshot: contentSnapshot, copiedAt: .now
        )
        items.insert(item, at: 0)
        if items.count > maxCount {
            items.removeLast(items.count - maxCount)
        }
        save()
    }

    func removeAll() {
        guard !items.isEmpty else { return }
        items.removeAll()
        save()
    }

    func remove(atOffsets offsets: IndexSet) {
        guard !offsets.isEmpty else { return }
        items.remove(atOffsets: offsets)
        save()
    }

    /// 把某条内容重新写入系统剪贴板（不重新 push 自己，避免刷栈；只更新时间移到最前）
    @discardableResult
    func recopy(_ item: ClipboardHistoryItem) -> Bool {
        let text = item.contentSnapshot
        guard !text.isEmpty else { return false }
        let pb = NSPasteboard.general
        pb.clearContents()
        let ok = pb.setString(text, forType: .string)
        if ok {
            if let idx = items.firstIndex(where: { $0.id == item.id }) {
                var moved = items.remove(at: idx)
                moved.copiedAt = .now
                items.insert(moved, at: 0)
                save()
            }
        }
        return ok
    }
}

/// 扩展 ClipboardService：每次 copy → 顺手进历史
@MainActor
enum ClipboardService {
    /// 复制文本到系统剪贴板，可选地写入复制历史（默认写）。
    @discardableResult
    static func copy(_ text: String, noteID: UUID? = nil, noteTitle: String = "", pushHistory: Bool = true) -> Bool {
        let pb = NSPasteboard.general
        pb.clearContents()
        let ok = pb.setString(text, forType: .string)
        if ok && pushHistory {
            ClipboardHistoryStore.shared.push(noteID: noteID, noteTitle: noteTitle, contentSnapshot: text)
        }
        return ok
    }
}
