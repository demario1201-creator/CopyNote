import Foundation
import Observation
import OSLog

/// 便签存储：内存数组 + JSON 文件持久化 + 关键字搜索。
@Observable
final class NoteStore {
    private static let logger = Logger(subsystem: "com.vividz.CopyNote", category: "NoteStore")
    private static let autoBackupRetentionDays = 7

    enum SortOrder: String, Codable, CaseIterable, Identifiable {
        case updatedDesc = "最近更新"
        case updatedAsc  = "最早更新"
        case createdDesc = "最近创建"
        case createdAsc  = "最早创建"
        case titleAsc    = "标题 A→Z"
        case titleDesc   = "标题 Z→A"

        var id: String { rawValue }
        var symbol: String {
            switch self {
            case .updatedDesc, .createdDesc: return "arrow.down"
            case .updatedAsc,  .createdAsc:  return "arrow.up"
            case .titleAsc:                  return "textformat.abc"
            case .titleDesc:                 return "textformat.abc.dottedunderline"
            }
        }
    }

    private(set) var notes: [Note] = []
    /// 所有出现过的标签缓存（去重 + 按使用频率降序，随 notes 变更重建，避免视图重绘时反复全量统计）
    private(set) var allTags: [String] = []
    /// 若启动加载 notes.json 发生损坏，记录挪存后的原文件路径以便提示用户恢复
    private(set) var corruptedBackupURL: URL?
    /// 最近一次存储层读写错误（便于排查与测试）
    private(set) var lastErrorMessage: String?

    var sortOrder: SortOrder = .updatedDesc {
        didSet { sortInPlace() }
    }

    private let fileURL: URL
    private let prefsURL: URL
    private let backupDir: URL

    init(storageDirectory: URL? = nil) {
        let fm = FileManager.default
        let dir: URL
        if let storageDirectory {
            dir = storageDirectory
        } else {
            let support = fm.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
                ?? URL(fileURLWithPath: NSTemporaryDirectory())
            dir = support.appendingPathComponent("CopyNote", isDirectory: true)
        }
        try? fm.createDirectory(at: dir, withIntermediateDirectories: true)
        self.fileURL = dir.appendingPathComponent("notes.json")
        self.prefsURL = dir.appendingPathComponent("prefs.json")
        self.backupDir = dir.appendingPathComponent("backups", isDirectory: true)
        try? fm.createDirectory(at: self.backupDir, withIntermediateDirectories: true)
        loadPrefs()
        load()
        sortInPlace()
        rebuildTagCache()
    }

    // MARK: - Persistence

    private func loadPrefs() {
        guard let data = try? Data(contentsOf: prefsURL) else { return }
        if let order = try? JSONDecoder().decode(SortOrder.self, from: data) {
            sortOrder = order
        }
    }

    private func savePrefs() {
        do {
            let data = try JSONEncoder().encode(sortOrder)
            try data.write(to: prefsURL, options: .atomic)
        } catch {
            lastErrorMessage = error.localizedDescription
            Self.logger.error("Failed to save prefs: \(error.localizedDescription, privacy: .public)")
        }
    }

    private func load() {
        let fm = FileManager.default
        guard fm.fileExists(atPath: fileURL.path) else { return }
        do {
            let data = try Data(contentsOf: fileURL)
            let decoder = JSONDecoder()
            decoder.dateDecodingStrategy = .iso8601
            notes = try decoder.decode([Note].self, from: data)
            corruptedBackupURL = nil
            lastErrorMessage = nil
        } catch {
            // 读取或解码失败：保留损坏现场，避免后续保存静默覆盖原始数据
            lastErrorMessage = error.localizedDescription
            corruptedBackupURL = preserveCorruptedFile()
            Self.logger.error("Failed to load notes.json: \(error.localizedDescription, privacy: .public)")
        }
    }

    private func preserveCorruptedFile() -> URL? {
        let fm = FileManager.default
        guard fm.fileExists(atPath: fileURL.path) else { return nil }
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyyMMdd-HHmmss"
        let stamp = formatter.string(from: Date())
        let target = fileURL.deletingLastPathComponent()
            .appendingPathComponent("notes-corrupted-\(stamp).json")
        do {
            if fm.fileExists(atPath: target.path) {
                try fm.removeItem(at: target)
            }
            try fm.moveItem(at: fileURL, to: target)
            return target
        } catch {
            Self.logger.error("Failed to preserve corrupted notes.json: \(error.localizedDescription, privacy: .public)")
            return nil
        }
    }

    /// 弹窗已展示后清除待提醒状态
    func clearCorruptedBackupNotice() {
        corruptedBackupURL = nil
    }

    private func save(now: Date = Date()) {
        do {
            let encoder = JSONEncoder()
            encoder.dateEncodingStrategy = .iso8601
            encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
            let data = try encoder.encode(notes)
            try data.write(to: fileURL, options: .atomic)
            lastErrorMessage = nil
            performDailyBackup(now: now)
        } catch {
            lastErrorMessage = error.localizedDescription
            Self.logger.error("Failed to save notes.json: \(error.localizedDescription, privacy: .public)")
        }
    }

    // MARK: - F8 Auto Backup

    /// 判断文件名是否为自动每日备份（notes-YYYYMMDD.json），避免误删用户手动备份（notes-manual-*.json）
    static func isAutoBackupFilename(_ name: String) -> Bool {
        guard name.hasPrefix("notes-"), name.hasSuffix(".json") else { return false }
        let middle = name.dropFirst("notes-".count).dropLast(".json".count)
        return middle.count == 8 && middle.allSatisfy(\.isNumber)
    }

    /// 每日自动备份：如果今天还没备份过，复制 notes.json → backups/notes-YYYYMMDD.json
    /// 仅清理超过 7 天的自动备份，保留所有用户手动备份。
    func performDailyBackup(now: Date = Date()) {
        let fm = FileManager.default
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyyMMdd"
        let today = formatter.string(from: now)
        let backupURL = backupDir.appendingPathComponent("notes-\(today).json")

        // 今天未备份则创建今日快照
        if !fm.fileExists(atPath: backupURL.path), fm.fileExists(atPath: fileURL.path) {
            try? fm.copyItem(at: fileURL, to: backupURL)
        }

        // 仅清理超过 7 天的自动备份，不触碰手动备份
        if let files = try? fm.contentsOfDirectory(at: backupDir,
                                                    includingPropertiesForKeys: [.contentModificationDateKey],
                                                    options: [.skipsHiddenFiles]) {
            let cutoff = now.addingTimeInterval(-TimeInterval(Self.autoBackupRetentionDays) * 24 * 3600)
            for file in files where Self.isAutoBackupFilename(file.lastPathComponent) {
                if let mdate = try? file.resourceValues(forKeys: [.contentModificationDateKey])
                    .contentModificationDate,
                    mdate < cutoff {
                    try? fm.removeItem(at: file)
                }
            }
        }
    }

    /// 公开备份目录路径（供设置面板使用）
    var backupDirectoryURL: URL { backupDir }

    /// 备份记录：返回 backups/ 目录下的所有 json 文件（按日期降序）
    func backupFiles() -> [(url: URL, date: Date, size: Int64)] {
        let fm = FileManager.default
        guard let files = try? fm.contentsOfDirectory(at: backupDir,
                                                      includingPropertiesForKeys: [.contentModificationDateKey, .fileSizeKey],
                                                      options: [.skipsHiddenFiles]) else {
            return []
        }
        var result: [(URL, Date, Int64)] = []
        for file in files where file.pathExtension == "json" {
            let rv = try? file.resourceValues(forKeys: [.contentModificationDateKey, .fileSizeKey])
            let date = rv?.contentModificationDate ?? .distantPast
            let size = rv?.fileSize ?? 0
            result.append((file, date, Int64(size)))
        }
        result.sort { $0.1 > $1.1 }
        return result
    }

    /// 立即手动备份一份（供设置面板「立即备份」按钮使用）
    @discardableResult
    func createBackupNow() -> URL? {
        let fm = FileManager.default
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyyMMdd-HHmmss"
        let stamp = formatter.string(from: Date())
        let backupURL = backupDir.appendingPathComponent("notes-manual-\(stamp).json")
        guard fm.fileExists(atPath: fileURL.path) else { return nil }
        do {
            try fm.copyItem(at: fileURL, to: backupURL)
            return backupURL
        } catch {
            lastErrorMessage = error.localizedDescription
            Self.logger.error("Failed to create manual backup: \(error.localizedDescription, privacy: .public)")
            return nil
        }
    }

    // MARK: - CRUD

    @discardableResult
    func add(_ note: Note = Note(title: "", content: "")) -> Note {
        notes.insert(note, at: 0)
        sortInPlace()
        rebuildTagCache()
        save()
        return note
    }

    /// 批量导入便签：按 ID 去重后一次性排序并写盘，避免逐条导入反复全量落盘。
    @discardableResult
    func importBatch(_ incoming: [Note]) -> Int {
        var seenIDs = Set(notes.map(\.id))
        var toAdd: [Note] = []
        for note in incoming {
            if seenIDs.insert(note.id).inserted {
                toAdd.append(note)
            }
        }
        guard !toAdd.isEmpty else { return 0 }
        notes.insert(contentsOf: toAdd, at: 0)
        sortInPlace()
        rebuildTagCache()
        save()
        return toAdd.count
    }

    func update(_ note: Note) {
        guard let i = notes.firstIndex(where: { $0.id == note.id }) else { return }
        var n = note
        n.updatedAt = .now
        notes[i] = n
        sortInPlace()
        rebuildTagCache()
        save()
    }

    /// 用备份数据替换当前所有便签（供设置面板「恢复备份」使用）
    func replaceNotes(_ newNotes: [Note]) {
        notes = newNotes
        sortInPlace()
        rebuildTagCache()
        save()
    }

    func delete(_ note: Note) {
        notes.removeAll { $0.id == note.id }
        rebuildTagCache()
        save()
    }

    // MARK: - F3 星标/锁定 + F5 Duplicate

    /// 切换便签的星标状态（会触发重排 + 持久化）。
    func togglePinned(_ note: Note) {
        guard let i = notes.firstIndex(where: { $0.id == note.id }) else { return }
        notes[i].isPinned.toggle()
        notes[i].updatedAt = .now
        sortInPlace()
        save()
    }

    /// 切换便签的锁定状态。
    func toggleLocked(_ note: Note) {
        guard let i = notes.firstIndex(where: { $0.id == note.id }) else { return }
        notes[i].isLocked.toggle()
        notes[i].updatedAt = .now
        sortInPlace()
        save()
    }

    /// F5：复制一条新便签（ID/时间重置，保留标题/内容/标签/颜色/星标，不保留锁定）。
    @discardableResult
    func duplicate(_ note: Note) -> Note {
        let copy = Note(title: note.title.isEmpty ? "" : note.title + " 副本",
                        content: note.content,
                        tags: note.tags,
                        colorHex: note.colorHex,
                        isPinned: note.isPinned,
                        isLocked: false)
        notes.insert(copy, at: 0)
        sortInPlace()
        rebuildTagCache()
        save()
        return copy
    }

    // MARK: - Sorting

    /// 变更排序顺序（会持久化到 prefs.json）。
    func setSortOrder(_ order: SortOrder) {
        sortOrder = order
        savePrefs()
    }

    private func sortInPlace() {
        // F3：星标（isPinned=true）始终排最前；组内按 sortOrder 排序。
        notes.sort { a, b in
            if a.isPinned != b.isPinned { return a.isPinned && !b.isPinned }
            switch sortOrder {
            case .updatedDesc: return a.updatedAt > b.updatedAt
            case .updatedAsc:  return a.updatedAt < b.updatedAt
            case .createdDesc: return a.createdAt > b.createdAt
            case .createdAsc:  return a.createdAt < b.createdAt
            case .titleAsc:    return (a.title.isEmpty ? a.content : a.title)
                .localizedCompare(b.title.isEmpty ? b.content : b.title) == .orderedAscending
            case .titleDesc:   return (a.title.isEmpty ? a.content : a.title)
                .localizedCompare(b.title.isEmpty ? b.content : b.title) == .orderedDescending
            }
        }
    }

    // MARK: - Search

    /// 多关键词（空格分隔，AND），跨标题与内容与标签，大小写/音调不敏感。
    func search(_ keyword: String) -> [Note] {
        let terms = keyword.split(whereSeparator: { $0.isWhitespace }).map(String.init)
        guard !terms.isEmpty else { return notes }
        return notes.filter { note in
            terms.allSatisfy { term in
                note.title.localizedCaseInsensitiveContains(term)
                    || note.content.localizedCaseInsensitiveContains(term)
                    || note.tags.contains { $0.localizedCaseInsensitiveContains(term) }
            }
        }
    }

    /// 按标签筛选（标签为 nil 时返回全部）。
    func filter(byTag tag: String?) -> [Note] {
        guard let tag, !tag.isEmpty else { return notes }
        return notes.filter { $0.tags.contains(tag) }
    }

    // MARK: - Tags

    /// 重建标签词频缓存（去重 + 按使用频率降序，同频按字典序稳定排序）。
    private func rebuildTagCache() {
        var counts: [String: Int] = [:]
        for note in notes {
            for tag in note.tags {
                counts[tag, default: 0] += 1
            }
        }
        allTags = counts.sorted { ($0.value, $1.key) > ($1.value, $0.key) }.map(\.key)
    }

    /// 给指定便签添加标签（去重）。
    func addTag(_ tag: String, to note: Note) {
        guard let i = notes.firstIndex(where: { $0.id == note.id }) else { return }
        let clean = tag.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !clean.isEmpty, !notes[i].tags.contains(clean) else { return }
        notes[i].tags.append(clean)
        notes[i].updatedAt = .now
        sortInPlace()
        rebuildTagCache()
        save()
    }

    /// 从指定便签移除标签。
    func removeTag(_ tag: String, from note: Note) {
        guard let i = notes.firstIndex(where: { $0.id == note.id }) else { return }
        notes[i].tags.removeAll { $0 == tag }
        notes[i].updatedAt = .now
        sortInPlace()
        rebuildTagCache()
        save()
    }
}
