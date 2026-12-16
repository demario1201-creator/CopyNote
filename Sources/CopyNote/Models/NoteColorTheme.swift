import Foundation
import SwiftUI

/// 便签颜色主题：默认 + 6 种预设色卡，区分亮色/暗黑模式提供细腻的卡片与纸张质感。
enum NoteColorTheme: String, Codable, CaseIterable, Identifiable {
    case `default`  // 无色（跟随系统玻璃面）
    case yellow     // 暖黄：经典便签
    case green      // 薄荷绿
    case blue       // 晴空蓝
    case pink       // 樱花粉
    case orange     // 南瓜橙
    case purple     // 薰衣紫

    var id: String { rawValue }

    /// 主题展示名（随 LanguageManager 动态切换中/英）
    var name: String {
        switch self {
        case .default: return AppStrings.ColorTheme.default
        case .yellow:  return AppStrings.ColorTheme.yellow
        case .green:   return AppStrings.ColorTheme.green
        case .blue:    return AppStrings.ColorTheme.blue
        case .pink:    return AppStrings.ColorTheme.pink
        case .orange:  return AppStrings.ColorTheme.orange
        case .purple:  return AppStrings.ColorTheme.purple
        }
    }

    /// 卡片背景色（亮/暗自适应，保持通透层次）
    func cardTint(for colorScheme: ColorScheme) -> Color {
        let isDark = (colorScheme == .dark)
        switch self {
        case .default:
            return isDark ? Color.white.opacity(0.055) : Color.white.opacity(0.55)
        case .yellow:
            return Color.yellow.opacity(isDark ? 0.14 : 0.14)
        case .green:
            return Color.green.opacity(isDark ? 0.14 : 0.11)
        case .blue:
            return Color.blue.opacity(isDark ? 0.15 : 0.11)
        case .pink:
            return Color.pink.opacity(isDark ? 0.15 : 0.11)
        case .orange:
            return Color.orange.opacity(isDark ? 0.15 : 0.12)
        case .purple:
            return Color.purple.opacity(isDark ? 0.16 : 0.11)
        }
    }

    /// 兼容旧调用（默认按亮色参数返回）
    var cardTint: Color { cardTint(for: .light) }

    /// 编辑器纸张渐变色（暗黑模式避免硬编码白色发灰）
    func paperGradientColors(for colorScheme: ColorScheme) -> [Color] {
        let isDark = (colorScheme == .dark)
        switch self {
        case .default:
            return isDark
                ? [Color.white.opacity(0.05), Color.white.opacity(0.02)]
                : [Color.primary.opacity(0.02), Color.white.opacity(0.35)]
        case .yellow:
            return isDark
                ? [swatch.opacity(0.16), swatch.opacity(0.05)]
                : [Color.yellow.opacity(0.24), Color.yellow.opacity(0.08)]
        case .green:
            return isDark
                ? [swatch.opacity(0.15), swatch.opacity(0.05)]
                : [Color.green.opacity(0.18), Color.green.opacity(0.06)]
        case .blue:
            return isDark
                ? [swatch.opacity(0.16), swatch.opacity(0.05)]
                : [Color.blue.opacity(0.18), Color.blue.opacity(0.06)]
        case .pink:
            return isDark
                ? [swatch.opacity(0.16), swatch.opacity(0.05)]
                : [Color.pink.opacity(0.18), Color.pink.opacity(0.06)]
        case .orange:
            return isDark
                ? [swatch.opacity(0.16), swatch.opacity(0.05)]
                : [Color.orange.opacity(0.20), Color.orange.opacity(0.07)]
        case .purple:
            return isDark
                ? [swatch.opacity(0.17), swatch.opacity(0.06)]
                : [Color.purple.opacity(0.18), Color.purple.opacity(0.06)]
        }
    }

    /// 编辑器外围纸色（更柔和，衬托正文输入区）
    func editorBackdropColors(for colorScheme: ColorScheme) -> [Color] {
        let isDark = (colorScheme == .dark)
        switch self {
        case .default:
            return isDark
                ? [Color.white.opacity(0.02), Color.clear]
                : [Color.primary.opacity(0.015), Color.clear]
        default:
            return isDark
                ? [swatch.opacity(0.09), Color.clear]
                : [swatch.opacity(0.14), Color.white.opacity(0.12)]
        }
    }

    /// 色卡圆点实色（用于色卡选择器与迷你条）
    var swatch: Color {
        switch self {
        case .default: return Color.primary.opacity(0.22)
        case .yellow:  return Color(red: 0.98, green: 0.85, blue: 0.32)
        case .green:   return Color(red: 0.52, green: 0.85, blue: 0.62)
        case .blue:    return Color(red: 0.46, green: 0.72, blue: 0.98)
        case .pink:    return Color(red: 0.98, green: 0.65, blue: 0.75)
        case .orange:  return Color(red: 0.98, green: 0.72, blue: 0.45)
        case .purple:  return Color(red: 0.76, green: 0.62, blue: 0.95)
        }
    }

    /// 色卡外圈描边色
    var swatchStroke: Color {
        switch self {
        case .default: return Color.primary.opacity(0.32)
        default:       return swatch.opacity(0.75)
        }
    }
}

extension NoteColorTheme {
    /// 从 colorHex（String）安全构造；空或未知 → .default
    init(fromHex hex: String?) {
        guard let hex = hex, let t = NoteColorTheme(rawValue: hex) else {
            self = .default
            return
        }
        self = t
    }

    var toHex: String { rawValue }
}
