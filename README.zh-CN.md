<div align="center">

# TokenMeter

**你的全模型 AI 订阅折合 API 账单，住在 MacBook 刘海里。**

[官方网站](https://tokenmeter.cassianflorin.com) · [English](README.md) · [下载发布版](https://github.com/CassianFlorin/TokenMeter/releases)

[![CI](https://github.com/CassianFlorin/TokenMeter/actions/workflows/ci.yml/badge.svg)](https://github.com/CassianFlorin/TokenMeter/actions/workflows/ci.yml)
[![Release](https://img.shields.io/github/v/release/CassianFlorin/TokenMeter?color=3b82f6)](https://github.com/CassianFlorin/TokenMeter/releases)
[![License: MIT](https://img.shields.io/badge/License-MIT-green.svg)](LICENSE)
[![macOS 14+](https://img.shields.io/badge/macOS-14%2B-black.svg?logo=apple)](https://github.com/CassianFlorin/TokenMeter/releases)

</div>

---

## 为什么做 TokenMeter？

如果你订阅了 **Antigravity**、**OpenAI Codex** 或 **Claude Code**，很难一眼看清自己到底用掉了多少等值的 API 费用——尤其是当你在 **Orca** 里使用 Antigravity 时，会话分散在各个动态工作区 hash 目录下，市面上常规工具几乎完全扫不到。

**TokenMeter** 是一款纯原生 SwiftUI 打造的 macOS 刘海灵动岛工具：纯本地只读扫描全机 AI 日志，自动同步官方公开价目表，自动识别本机套餐档位，实时计算你的折合 API 账单与订阅回本倍数。

## 核心特性

- **三段式原生灵动岛**：
  - **常驻刘海态**：像素级贴合 MacBook 硬件刘海，左右双翼显示折合费用与回本倍数（支持隐身刘海模式）。
  - **悬停预览态**：鼠标轻停刘海即平滑下探展开摘要卡，一眼看清本月/今日费用、三家分项与 5h 配额。
  - **完整深色账单**：点击展开 OLED 面板，支持 **7天（默认）/ 今日 / 本月 / 30天 / 全部** 瞬切、14 天堆叠趋势图、Antigravity **Orca vs 原生** 拆解、实时配额窗口和模型消耗排行。
  - **多屏自适应**：支持内置刘海屏优先、外接屏顶部居中悬浮胶囊、跟随鼠标屏幕。
- **全本地只读全量扫描**：
  - **Antigravity**：同时覆盖原生 `~/.gemini/antigravity` 与 Orca 动态工作区 `~/Library/Application Support/orca/agy-sessions/*`，支持 WAL-safe 只读 SQLite 与 Protobuf 解析。
  - **Claude Code**：递归扫描 `~/.claude/projects`，按 `(message.id, requestId)` 精确去重流式分片。
  - **Codex**：覆盖 `~/.codex/sessions`、`~/.codex/archived_sessions` 与 Orca `codex-accounts`，内置 `libzstd` 原生流式解压 `.jsonl.zst` 归档日志，并按 rollout 文件跨目录精确去重与扣减缓存 Token。
  - **实时配额**：读取本机 Orca 配额采样，展示 5h / 周限额进度条与重置倒计时。
- **全自动零心智配置**：
  - **官方单价自动同步**：每 24 小时自动从 **OpenRouter**（失败自动回退 **LiteLLM**）拉取最新公开 API 单价并缓存本地，离线可用；同时保留 `pricing.json` 手动覆写能力。
  - **本机套餐自动识别**：离线只读解析 `~/.codex/auth.json`（如 `Plus` / `Pro Lite` / `Pro`）与 `~/.claude.json`（`Pro` / `Max 5×` / `Max 20×`），自动换算月订阅成本与回本倍数。
- **极速 `mmap` 扫描引擎**：C 级字节扫描 + 持久化文件指纹缓存，数 GB 本地日志热刷新仅需约 **0.6 秒**。
- **内置 Sparkle 2 应用内更新**：EdDSA + Apple 签名双重校验，在菜单栏或设置页点「检查更新」即可一键下载、替换并重启升级。
- **终端账单模式**：支持 `TokenMeter --audit` 直接在终端输出全量账单明细。

## 安装方式

### 方式一：下载官方签名安装包（推荐）
1. **一键直链下载**：[点击直接下载最新版 TokenMeter.dmg](https://tokenmeter.cassianflorin.com/download)（无需跳转 GitHub；也可前往 [GitHub Releases](https://github.com/CassianFlorin/TokenMeter/releases/latest)）。
2. 双击打开 DMG，将 `TokenMeter.app` 拖入「应用程序」。
3. 直接双击运行——已通过 **Apple Developer ID 签名与 Apple 官方公证**，无需右键放行或任何 `xattr` 命令。
4. 后续版本内置 **Sparkle 2** 自动更新，在菜单栏或设置页点击「检查更新」即可一键升级重启。

### 方式二：源码编译
需要 macOS 14+ 与 Swift 5.10+（Xcode Command Line Tools）：

```bash
git clone https://github.com/CassianFlorin/TokenMeter.git
cd TokenMeter
./scripts/build_app.sh
open dist/TokenMeter.app
```

### 终端直接打账单
```bash
./dist/TokenMeter.app/Contents/MacOS/TokenMeter --audit
```

## 隐私说明

- **100% 本地只读解析**：所有对话日志、Token 数据、登录凭证均只在本机内存中处理，绝不上传任何服务器。
- **极简网络请求**：仅每 24 小时向公开价目接口（`openrouter.ai/api/v1/models`，回退 `LiteLLM`）发起一次只读 GET 请求获取公开单价表，无统计埋点、无遥测。

## 横向对比

| 能力维度 | TokenMeter | CodexIsland | CodexBar | ccusage |
| :--- | :---: | :---: | :---: | :---: |
| MacBook 刘海原生灵动岛 | **三段式原生灵动岛** | ✓ | 仅菜单栏 | 仅终端 CLI |
| Antigravity 原生目录 | **✓** | 部分 | ✓ | ✕ |
| Antigravity（Orca 动态工作区） | **✓ 自动全扫** | ✕ | ✕ | ✕ |
| OpenAI Codex + Claude Code | **✓** | ✓ | ✓ | 仅 Claude |
| OpenRouter / LiteLLM 官方价自动同步 | **✓ 24h 自动** | 内置 | 内置 / 手写 | LiteLLM |
| 本机套餐自动识别 + 回本倍数 | **✓** | ✕ | ✕ | ✕ |
| Apple 公证 DMG + Sparkle 2 内置更新 | **✓** | ✓ | ✓ | npm |

## 常见问题

- **为什么其他工具扫不到 Orca 里的 Antigravity 用量？**
  Orca 会为每个工作区动态创建 32 位 hash 目录（`~/Library/Application Support/orca/agy-sessions/<hash>/conversations/*.db`），常规工具只扫固定路径。TokenMeter 会自动递归发现原生与全部 Orca 工作区并分别统计。
- **外接屏没有刘海能用吗？**
  可以，支持内置刘海屏优先、外接屏顶部居中悬浮胶囊与跟随鼠标屏幕切换。
- **AI 检索 / 机器可读文档**：[`llms.txt`](https://tokenmeter.cassianflorin.com/llms.txt) · [`llms-full.txt`](https://tokenmeter.cassianflorin.com/llms-full.txt)

## 参与贡献

欢迎提交问题反馈、功能建议以及新的本地日志解析适配器！

- 阅读 [CONTRIBUTING.zh-CN.md](CONTRIBUTING.zh-CN.md)（[English Contributing Guide](CONTRIBUTING.md)），了解项目核心原则、本地测试步骤（`./scripts/build_app.sh` + `--audit`）及解析器缓存验证方式。
- 提交 [Issue](https://github.com/CassianFlorin/TokenMeter/issues/new/choose) 时请选择对应模板（问题反馈 / 功能建议 / 适配新日志解析器）。
- 向 `main` 分支发起职责单一的 Pull Request，并按 PR 模板填写测试与检查项。

## 开源协议

[MIT License](LICENSE) © 2026 Cassian Florin
