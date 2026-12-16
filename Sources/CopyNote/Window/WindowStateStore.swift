import Foundation
import CoreGraphics

/// 窗口与悬浮条状态持久化（UserDefaults）：
/// 保存主窗口位置与尺寸、置顶开关、迷你悬浮条吸附边缘与垂直位置。
final class WindowStateStore {
    static let shared = WindowStateStore()

    private enum Keys {
        static let mainFrame = "copynote.window.mainFrame"
        static let isPinned = "copynote.window.isPinned"
        static let miniEdge = "copynote.window.miniEdge"
        static let miniY = "copynote.window.miniY"
    }

    private let defaults: UserDefaults

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
    }

    // MARK: - 主窗口位置与尺寸

    func saveMainWindowFrame(_ frame: CGRect) {
        guard frame.width >= 200, frame.height >= 200 else { return }
        let dict: [String: Double] = [
            "x": frame.origin.x,
            "y": frame.origin.y,
            "width": frame.size.width,
            "height": frame.size.height
        ]
        defaults.set(dict, forKey: Keys.mainFrame)
    }

    func loadMainWindowFrame() -> CGRect? {
        guard let dict = defaults.dictionary(forKey: Keys.mainFrame) as? [String: Double],
              let x = dict["x"],
              let y = dict["y"],
              let w = dict["width"],
              let h = dict["height"],
              w >= 200, h >= 200 else {
            return nil
        }
        return CGRect(x: x, y: y, width: w, height: h)
    }

    /// 校验已保存的 frame 是否仍与任一可用屏幕相交；若完全落在离线屏幕外，则居中回到主屏并保留尺寸。
    static func validatedFrame(_ saved: CGRect,
                               availableVisibleFrames: [CGRect],
                               fallbackVisibleFrame: CGRect?,
                               minSize: CGSize = CGSize(width: 400, height: 400)) -> CGRect {
        let clampedW = max(saved.width, minSize.width)
        let clampedH = max(saved.height, minSize.height)
        let candidate = CGRect(x: saved.origin.x, y: saved.origin.y, width: clampedW, height: clampedH)

        // 只要与任一屏幕可见区域有足够交集（避免只露 1px 找不到窗口），就沿用上次位置
        let hasUsableIntersection = availableVisibleFrames.contains { vf in
            let inter = candidate.intersection(vf)
            return !inter.isNull && inter.width >= 80 && inter.height >= 80
        }
        if hasUsableIntersection {
            return candidate
        }

        // 回退到主屏居中，并夹取尺寸不超过主屏可见区域
        guard let vf = fallbackVisibleFrame else { return candidate }
        let finalW = min(clampedW, vf.width)
        let finalH = min(clampedH, vf.height)
        return CGRect(x: vf.midX - finalW / 2,
                      y: vf.midY - finalH / 2,
                      width: finalW,
                      height: finalH)
    }

    // MARK: - 置顶状态

    var isPinned: Bool {
        get { defaults.bool(forKey: Keys.isPinned) }
        set { defaults.set(newValue, forKey: Keys.isPinned) }
    }

    // MARK: - 迷你条吸附位置

    func saveMiniPosition(edge: MiniEdge, y: CGFloat) {
        defaults.set(edge.rawValue, forKey: Keys.miniEdge)
        defaults.set(Double(y), forKey: Keys.miniY)
    }

    func loadMiniPosition() -> (edge: MiniEdge, y: CGFloat)? {
        guard let raw = defaults.string(forKey: Keys.miniEdge),
              let edge = MiniEdge(rawValue: raw),
              defaults.object(forKey: Keys.miniY) != nil else {
            return nil
        }
        return (edge, CGFloat(defaults.double(forKey: Keys.miniY)))
    }
}
