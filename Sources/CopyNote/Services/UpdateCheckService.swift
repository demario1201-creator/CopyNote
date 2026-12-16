import Foundation
import Observation

/// 应用版本真源：优先读取 .app 包内 Info.plist，开发裸跑时回退到 fallback 常量。
enum AppVersion {
    static let fallback = "2.0.0"

    static var current: String {
        if let v = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String,
           !v.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            return v
        }
        return fallback
    }
}

/// 语义化版本号（支持 "v1.8.0"、"1.10.2"、"1.8.0-beta.1" 等格式）。
struct SemanticVersion: Comparable, Equatable, Hashable {
    let major: Int
    let minor: Int
    let patch: Int
    let prerelease: String?

    init?(_ raw: String) {
        var trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.hasPrefix("v") || trimmed.hasPrefix("V") {
            trimmed.removeFirst()
        }
        guard !trimmed.isEmpty else { return nil }

        // 拆分预发布后缀（如 1.8.0-beta.1）与构建元数据（+...）
        let withoutBuild = trimmed.split(separator: "+", maxSplits: 1).first.map(String.init) ?? trimmed
        let parts = withoutBuild.split(separator: "-", maxSplits: 1)
        let core = String(parts[0])
        let pre = parts.count > 1 ? String(parts[1]) : nil

        let nums = core.split(separator: ".").map(String.init)
        guard !nums.isEmpty, nums.count <= 3 else { return nil }
        guard let maj = Int(nums[0]), maj >= 0 else { return nil }
        let minVal: Int
        if nums.count >= 2 {
            guard let parsed = Int(nums[1]), parsed >= 0 else { return nil }
            minVal = parsed
        } else {
            minVal = 0
        }
        let patVal: Int
        if nums.count == 3 {
            guard let parsed = Int(nums[2]), parsed >= 0 else { return nil }
            patVal = parsed
        } else {
            patVal = 0
        }

        self.major = maj
        self.minor = minVal
        self.patch = patVal
        self.prerelease = pre
    }

    var displayString: String {
        if let prerelease, !prerelease.isEmpty {
            return "\(major).\(minor).\(patch)-\(prerelease)"
        }
        return "\(major).\(minor).\(patch)"
    }

    static func < (lhs: SemanticVersion, rhs: SemanticVersion) -> Bool {
        if lhs.major != rhs.major { return lhs.major < rhs.major }
        if lhs.minor != rhs.minor { return lhs.minor < rhs.minor }
        if lhs.patch != rhs.patch { return lhs.patch < rhs.patch }
        // 同主次修订号时：正式版（无 prerelease）高于预发布版
        switch (lhs.prerelease, rhs.prerelease) {
        case (nil, nil): return false
        case (nil, .some): return false
        case (.some, nil): return true
        case let (.some(l), .some(r)):
            return l.localizedStandardCompare(r) == .orderedAscending
        }
    }
}

/// 解析后的 GitHub Release 信息。
struct ReleaseInfo: Equatable {
    let tagName: String
    let version: SemanticVersion
    let title: String
    let notes: String
    let releaseURL: URL
    let downloadURL: URL?
    let publishedAt: Date?

    /// 优先取 .zip 安装包直链，否则回退到 Release 页面
    var preferredDownloadURL: URL {
        downloadURL ?? releaseURL
    }
}

/// 检查更新状态机。
enum UpdateCheckState: Equatable {
    case idle
    case checking
    case upToDate(currentVersion: String)
    case updateAvailable(ReleaseInfo)
    case failed(String)
}

/// GitHub Releases 响应模型（只解码需要的字段，零第三方依赖）。
private struct GitHubReleaseDTO: Decodable {
    struct AssetDTO: Decodable {
        let name: String
        let browserDownloadURL: String

        enum CodingKeys: String, CodingKey {
            case name
            case browserDownloadURL = "browser_download_url"
        }
    }

    let tagName: String
    let name: String?
    let body: String?
    let htmlURL: String
    let publishedAt: String?
    let assets: [AssetDTO]?

    enum CodingKeys: String, CodingKey {
        case tagName = "tag_name"
        case name
        case body
        case htmlURL = "html_url"
        case publishedAt = "published_at"
        case assets
    }
}

/// 原生检查更新服务：仅在用户主动触发时访问 GitHub Releases API，零后台遥测。
@MainActor
@Observable
final class UpdateChecker {
    typealias DataLoader = @Sendable (URLRequest) async throws -> (Data, URLResponse)

    nonisolated static let defaultEndpoint = URL(string: "https://api.github.com/repos/demario1201-creator/CopyNote/releases/latest")!
    static let shared = UpdateChecker()

    private(set) var state: UpdateCheckState = .idle
    private(set) var lastCheckedAt: Date?

    private let endpoint: URL
    private let currentVersionProvider: () -> String
    private let dataLoader: DataLoader
    private var activeTask: Task<Void, Never>?

    init(endpoint: URL = UpdateChecker.defaultEndpoint,
         currentVersionProvider: @escaping () -> String = { AppVersion.current },
         dataLoader: @escaping DataLoader = { request in
             try await URLSession.shared.data(for: request)
         }) {
        self.endpoint = endpoint
        self.currentVersionProvider = currentVersionProvider
        self.dataLoader = dataLoader
    }

    /// 主动发起一次检查更新（重复点击会自动忽略正在进行的请求）。
    func checkForUpdates() {
        if case .checking = state { return }
        activeTask?.cancel()
        activeTask = Task { [weak self] in
            await self?.performCheck()
        }
    }

    /// 供单元测试直接 await 验证检查结果。
    func performCheck() async {
        let currentRaw = currentVersionProvider()
        state = .checking

        var request = URLRequest(url: endpoint)
        request.httpMethod = "GET"
        request.timeoutInterval = 10
        request.cachePolicy = .reloadIgnoringLocalCacheData
        request.setValue("application/vnd.github+json", forHTTPHeaderField: "Accept")
        request.setValue("CopyNote/\(currentRaw)", forHTTPHeaderField: "User-Agent")

        do {
            let (data, response) = try await dataLoader(request)
            guard !Task.isCancelled else { return }

            if let http = response as? HTTPURLResponse {
                if http.statusCode == 404 {
                    // 仓库尚未发布正式 Release，按已是最新版本温和提示
                    lastCheckedAt = Date()
                    state = .upToDate(currentVersion: currentRaw)
                    return
                }
                guard (200..<300).contains(http.statusCode) else {
                    lastCheckedAt = Date()
                    if http.statusCode == 403 {
                        state = .failed(AppStrings.Update.rateLimited)
                    } else {
                        state = .failed(String(format: AppStrings.Update.httpError, http.statusCode))
                    }
                    return
                }
            }

            let dto = try JSONDecoder().decode(GitHubReleaseDTO.self, from: data)
            guard let latestVersion = SemanticVersion(dto.tagName),
                  let releaseURL = URL(string: dto.htmlURL) else {
                lastCheckedAt = Date()
                state = .failed(AppStrings.Update.parseError)
                return
            }

            let zipAssetURL: URL? = dto.assets?
                .first(where: { $0.name.lowercased().hasSuffix(".zip") })
                .flatMap { URL(string: $0.browserDownloadURL) }

            let publishedDate: Date? = dto.publishedAt.flatMap {
                ISO8601DateFormatter().date(from: $0)
            }

            let release = ReleaseInfo(
                tagName: dto.tagName,
                version: latestVersion,
                title: (dto.name?.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty == false)
                    ? dto.name!
                    : dto.tagName,
                notes: (dto.body ?? "").trimmingCharacters(in: .whitespacesAndNewlines),
                releaseURL: releaseURL,
                downloadURL: zipAssetURL,
                publishedAt: publishedDate
            )

            lastCheckedAt = Date()
            if let currentVersion = SemanticVersion(currentRaw), latestVersion > currentVersion {
                state = .updateAvailable(release)
            } else {
                state = .upToDate(currentVersion: currentRaw)
            }
        } catch {
            guard !Task.isCancelled else { return }
            lastCheckedAt = Date()
            state = .failed(String(format: AppStrings.Update.networkError, error.localizedDescription))
        }
    }
}
