<p align="center">
  <a href="#-为什么是-copynote">亮点</a> ·
  <a href="#-20-新体验">2.0 升级</a> ·
  <a href="#-快速开始">安装</a> ·
  <a href="#-快捷键与键盘流">快捷键</a> ·
  <a href="#-使用指南">指南</a> ·
  <a href="#-技术选型">技术</a> ·
  <a href="#-license">License</a>
</p>

<div align="center">

<img src="docs/copynote-icon.png" width="120" height="120" alt="CopyNote" />

# CopyNote

### 轻若鸿毛的 macOS 原生便签 · 单击即复制，键盘流秒取

常驻菜单栏与屏幕边缘，把「找片段 → 复制 → 切回工作」压缩成一次点击或一次回车。

[![Version](https://img.shields.io/badge/version-2.0.0-0ea5e9)](https://github.com/demario1201-creator/CopyNote/releases)
[![Platform](https://img.shields.io/badge/macOS-14%2B%20Universal-blue?logo=apple&logoColor=white)](https://github.com/demario1201-creator/CopyNote)
[![Bundle](https://img.shields.io/badge/size-~1.1%20MB-10b981)]()
[![零依赖](https://img.shields.io/badge/dependencies-none-brightgreen)]()
[![License](https://img.shields.io/badge/license-MIT-green)](LICENSE)
[![Stars](https://img.shields.io/github/stars/demario1201-creator/CopyNote?style=social)](https://github.com/demario1201-creator/CopyNote/stargazers)

**⚡ 单击与回车即拷** · **🫧 镜像迷你悬浮条** · **🌗 原生暗黑玻璃** · **🔒 纯本地隐私** · **🪶 1 MB 双架构原生**

</div>

---

## ✨ 为什么是 CopyNote

> 别的便签要「打开 App → 翻找 → 选中 → 复制 → 切走」，CopyNote 让你手不离键盘、眼不离当前窗口，**一秒取完就走**。

### ⚡ 快，是它的本能

- ⌨️ **Spotlight 式键盘流** -- `⌥ ⌘ N` 唤出主窗口自动聚焦搜索框，盲打筛选、`↑` / `↓` 选条、`Enter` 复制并自动收起回悬浮条（完美兼容中文输入法回车选词），`Esc` 逐层退回
- 🖱️ **单击即复制** -- 点任意便签卡片或色卡圆点，内容直入剪贴板；原生图标变形与绿色「已复制」轻胶囊即时反馈
- 🫧 **按边镜像迷你悬浮条** -- 窗口收成屏幕边缘一条彩标：悬停无缝向屏内滑出便签列表、滚动翻页、悬停高亮、点击即取，全程不抢前台焦点
- 🖐️ **自由拖动 & 记忆位置** -- 按住迷你条顶部拖拽点可移至左右边缘任意高度，松手平滑吸附并闪起边缘微高光；重启自动恢复窗口位置、置顶状态与停靠边
- 🎨 **色卡直达** -- 圆点即「最近颜色」，单击复制该色最近便签；右键菜单直接挑选同色全部便签

### 🧠 越用越顺手

- 📝 **Markdown 与草稿安全** -- 标题 / 粗体 / 链接 / 行内代码开箱即用，编辑实时预览、切色卡丝滑晕染；本地草稿机制确保点击「取消」真正放弃修改，不误伤原便签
- 👁️ **悬停完整预览** -- 鼠标移到卡片正文，完整内容以浮窗浮现，移开即收
- 🏷️ **多标签 + 流畅分组** -- 无限标签、按使用频率智能排序、一键按标签分组折叠
- 🔍 **智能多词搜索** -- 空格分隔多关键词（AND 逻辑），跨标题 / 内容 / 标签毫秒命中
- ⭐ **收藏置顶 & 锁定防误删** -- 星标便签始终置顶；锁定便签删除前二次确认
- 📋 **30 条复制历史** -- 最近 30 条自动留档，`⌘ ⇧ V` 随手回捞；支持本地持久化，关闭即刻清除历史文件保护隐私

### 🛡️ 原生、克制、值得托付

- 🌗 **亮 / 暗双模式精修** -- 独立适配暗黑模式玻璃卡片、顶部微高光描边与纸张配色，全面尊重系统「减弱动态效果」
- 🚀 **常驻工具标配** -- 内置「开机自动启动」与「仅菜单栏运行（隐藏 Dock 图标）」开关，彻底融入 macOS 桌面
- 🔒 **纯本地零追踪 + 数据容错** -- 便签全部存本机，无账号无上传；若意外遇到 JSON 损坏自动保留原文件不覆盖并引导恢复；每日自动快照保留 7 天，且永不误删手动备份
- 🌐 **真 · 即时双语切换** -- 简体中文 / English 全界面秒级切换，无需重启
- 🔄 **应用内检查更新** -- 菜单栏或「设置 → 关于」一键检查新版本，仅主动点击时联网

---

## 🎉 2.0 新体验

- **键盘流闭环**：全局热键唤出即搜、`↑` / `↓` 选条、`Enter` 快拷自动收起、`Esc` 清空/收起
- **视觉与动效全面焕新**：暗黑模式专属配色、自定义卡片选中态告别系统蓝条、迷你条按边镜像平滑展开、原生图标变形反馈
- **常驻与持久化补齐**：开机自启、隐藏 Dock 图标、窗口与悬浮条状态记忆、复制历史扩容至 30 条并支持持久化
- **更稳更轻**：损坏数据保护、手动备份防误删、编辑器真取消回滚、应用内检查更新，双架构（Apple Silicon + Intel）通用压缩包仅 **~1.1 MB**

---

## 📦 快速开始

### 方式一：下载 Release（推荐）

前往最新 [Release](https://github.com/demario1201-creator/CopyNote/releases) 下载 `CopyNote.zip`（通用包，同时支持 Apple Silicon 与 Intel Mac）→ 解压拖入「应用程序」即可。

<details>
<summary>⚠️ 首次打开被 macOS 拦截怎么办？</summary>

这是 macOS Gatekeeper 对**未签名 / 未公证**第三方应用的正常保护，任选其一（推荐①，只需一次）：

**① 右键 → 打开（最快）**
按住 `Control` 单击 `CopyNote.app` → **打开** → 再次确认 → 之后双击正常启动。

**② 系统设置放行**
「系统设置 → 隐私与安全性」→ 找到提示 → **仍要打开** → 二次确认。

**③ 命令行去除隔离标记**

```bash
xattr -dr com.apple.quarantine /Applications/CopyNote.app
```

</details>

### 方式二：源码编译与打包

```bash
git clone https://github.com/demario1201-creator/CopyNote.git
cd CopyNote

# 开发运行
bash script/build_and_run.sh run

# 构建当前架构 Release 包（~540 KB zip）
bash script/build_and_run.sh release

# 构建 Apple Silicon + Intel 双架构通用包（~1.1 MB zip）
bash script/build_and_run.sh universal
```

> 系统要求：macOS 14.0+ (Sonoma) · Apple Silicon & Intel 通用支持

---

## ⌨️ 快捷键与键盘流

> 全部快捷键可在「设置 → 快捷键」自定义，冲突自动提示。

| 快捷键 | 功能 | 作用域 |
| --- | --- | --- |
| `⌥ ⌘ N` | 唤出主窗口并聚焦搜索 / 收起为悬浮条 | 全局 |
| `↑` / `↓` | 在当前搜索或列表结果中上下选条 | 应用内 |
| `↵` | 复制选中项（或首条）并按偏好自动收起 | 应用内 |
| `Esc` | 依次关闭复制历史 → 清空搜索 → 收起为悬浮条 | 应用内 |
| `⌘ N` | 新建便签 | 应用内 |
| `⌘ E` | 编辑选中便签 | 应用内 |
| `⌘ D` | 复制一份副本 | 应用内 |
| `⌘ ↵` | 复制选中便签内容 | 应用内 |
| `⌘ ⇧ V` | 打开复制历史（最近 30 条） | 应用内 |
| `⌫` | 删除选中便签 | 应用内 |

---

## 🧭 使用指南

| 我想… | 怎么做 |
| --- | --- |
| 一秒键盘取用 | `⌥ ⌘ N` 唤出 → 直接打字筛选 → `↑`/`↓` 选条 → `↵` 复制并自动收起 |
| 新建 / 编辑便签 | 工具栏 ➕ 或 `⌘ N`；编辑时点「取消」自动放弃未保存修改 |
| 单击复制内容 | 点任意便签卡片、迷你条色点或 peek 列表项，即入剪贴板 |
| 查看完整内容 | 鼠标悬停便签正文，浮窗预览完整 Markdown |
| 收藏 / 锁定 | 卡片 ⭐ / 🔒 图标，或右键菜单 |
| 筛选与分组 | 顶部搜索框、标签胶囊条，或工具栏一键切换分组 / 紧凑视图 |
| 移动迷你条 | 按住迷你条顶部拖拽点移至左右边缘任意高度，松手自动吸附并记忆 |
| 隐藏 Dock / 开机自启 | 齿轮「设置 → 常规」一键开关 |
| 备份与导入导出 | 工具栏 JSON 导入导出；「设置 → 自动备份」一键快照与恢复 |
| 检查更新 | 菜单栏「检查更新…」或「设置 → 关于」点击检查 |

---

## 🛠️ 技术选型

纯原生 **SwiftUI + AppKit**（单 SwiftPM 包、零第三方依赖、双架构通用二进制）-- 没有 Electron，没有 WebView，不常驻臃肿运行时，把每一分资源都留给你的工作本身。

---

## 📄 License

[MIT](LICENSE) © 2026 [demario1201-creator](https://github.com/demario1201-creator)

---

<div align="center">

如果 CopyNote 帮你省下了每次「翻找 → 复制」的几秒钟，欢迎 Star 支持 ⭐

[🐛 报告问题](https://github.com/demario1201-creator/CopyNote/issues) · [💡 功能建议](https://github.com/demario1201-creator/CopyNote/discussions) · [📦 查看 Release](https://github.com/demario1201-creator/CopyNote/releases)

</div>
