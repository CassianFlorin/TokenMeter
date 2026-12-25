# 参与贡献 TokenMeter

[English](CONTRIBUTING.md) · **简体中文**

感谢你关注并愿意参与 **TokenMeter** 的开发！欢迎任何形式的贡献：问题反馈、功能建议、新增本地日志解析适配器、模型单价与名称归一化修复、界面与交互优化、文档完善以及官网（`website/`）维护。

---

## 贡献方式

- **问题反馈（Bug Report）**：反馈崩溃、统计金额异常、漏扫本地日志、刘海/多屏显示问题或自动更新故障。
- **功能建议（Feature Request）**：提出符合 TokenMeter 轻量、本地优先理念的新能力。
- **新增日志解析器**：在 `Sources/TokenMeter/Parsers/` 下适配新的 AI 编程工具或本地日志格式。
- **单价与套餐识别**：修复 `PricingCatalog.swift` 模型匹配、`PricingSyncService.swift` 同步逻辑或 `SubscriptionDetector.swift` 套餐识别。
- **UI 与交互**：优化三段式灵动岛、多屏自适应、分享卡片工坊或设置面板。
- **文档与官网**：同步维护文档以及 `website/` 落地页。

---

## 核心项目原则（必须遵守）

提交任何改动前，请确保遵守以下底线规则：

1. **本地优先 & 严格只读**：绝不修改、锁定或在第三方工具目录（`~/.gemini/antigravity`、`~/Library/Application Support/orca`、`~/.claude`、`~/.codex`）中产生副作用。读取 SQLite 数据库时必须使用 WAL-safe 只读模式。
2. **零遥测 & 严守隐私**：禁止添加统计埋点、崩溃上报或任何用户数据上传逻辑。唯一允许的出站请求是对公开价目表（OpenRouter / LiteLLM）和 Sparkle 更新源的只读 GET。严禁在 Issue、PR 或提交记录中包含真实对话日志、Prompt、API Key、认证文件或个人隐私数据。
3. **保持界面流畅**：日志扫描、`.zst` 解压、单价同步与聚合计算必须放在 `@MainActor` 之外执行。
4. **最小依赖**：避免引入笨重的第三方库，确保安装包轻量且兼容 Apple Developer ID 签名与公证。目前 `Package.swift` 仅依赖 `Sparkle`、`zstd` 以及系统 `sqlite3`。
5. **双语文档与发布纪律**：涉及用户可见功能变动时，请同步更新 [README.md](README.md) 与 [README.zh-CN.md](README.zh-CN.md)。不要在 PR 中修改签名公钥（`scripts/sparkle-public-key.txt`）、CI 发布密钥或推送版本 tag。

---

## 开发环境准备

### 环境要求

- **macOS 14.0+**（Sonoma 及以上）
- **Swift 5.10+**（Xcode Command Line Tools 或完整版 Xcode）
- **Node.js & Wrangler**（`npx wrangler`，可选，仅本地预览 `website/` 时需要）

### Fork 与分支流程

```bash
git clone https://github.com/<your-username>/TokenMeter.git
cd TokenMeter
git remote add upstream https://github.com/CassianFlorin/TokenMeter.git
git fetch upstream
git checkout -b feat/<topic> upstream/main
```

---

## 本地测试指南

目前 `Package.swift` 中尚无 `Tests/` XCTest 目标。本地验证采用「编译检查 + `--audit` 冒烟测试 + 解析器冷扫缓存验证 + GUI 手动回归 + 官网资产校验」的组合方式。

### 1. 快速编译检查

```bash
swift build
```

### 2. 构建本地 `.app` 包（Ad-hoc 自签名）

本地开发无需 Apple Developer ID 证书：

```bash
./scripts/build_app.sh
```

如需与 CI 打包流程保持一致：

```bash
TOKENMETER_ARCHIVE=1 ./scripts/build_app.sh
```

> **提示**：`scripts/package.sh` 仅用于维护者执行 Developer ID 签名与 Apple 公证发版。若你修改了版本号校验逻辑，只需运行 `./scripts/package.sh --check 1.1.0`。

### 3. CLI `--audit` 冒烟测试

所有 Swift 代码、日志解析器、单价计算、配额、套餐识别或聚合逻辑改动均须运行：

```bash
./dist/TokenMeter.app/Contents/MacOS/TokenMeter --audit
```

重点检查输出：

- 5 个时间范围（`today`、`7d`、`thisMonth`、`30d`、`all`）均正常输出，无崩溃、`NaN` 或负数。
- 各工具总计以及 Antigravity 的 **Native** / **Orca** 子来源统计是否合理。
- 模型单价标签（`[official]` 与 `[ref]`）以及 `Pricing Source` 来源是否符合预期。
- `Quotas`、`Detected Subscriptions` 与 `Files scanned` 文件数是否与本机情况一致。

### 4. 解析器冷扫缓存验证（改 Parser 必看）

各扫描器会在 `~/Library/Application Support/TokenMeter/` 下持久化文件指纹缓存：

| 文件名 | 所属模块 |
| :--- | :--- |
| `cache-agy-v1.json` | `AntigravityScanner.swift` |
| `cache-claude-v1.json` | `ClaudeCodeScanner.swift` |
| `cache-codex-v2.json` | `CodexScanner.swift` |
| `synced_pricing.json` | `PricingSyncService.swift` |
| `pricing.json` | 用户手动单价覆盖 |
| `settings.json` | 用户偏好设置 |

修改解析器逻辑后，请先删除对应的 `cache-*.json`，再重新运行 `--audit`，确保未变动的文件也会被重新解析：

```bash
rm -f ~/Library/Application\ Support/TokenMeter/cache-codex-v2.json
./dist/TokenMeter.app/Contents/MacOS/TokenMeter --audit
```

如果你修改了缓存记录的数据结构或字段提取语义，请**递增缓存文件名版本号**（例如 `cache-codex-v2.json` → `cache-codex-v3.json`），避免旧用户继续命中过期缓存。

### 5. GUI 交互回归测试

涉及灵动岛 UI、窗口行为、刘海几何、分享卡片工坊或设置面板的改动必须手动启动验证：

```bash
pkill -x TokenMeter || true
open dist/TokenMeter.app
```

检查清单：

- **三段式灵动岛**：收起态（含隐身刘海模式）→ 悬停预览态 → 完整 OLED 面板（切换 `7d / 今日 / 本月 / 30d / 全部`）。
- **多屏模式**：内置刘海屏优先、外接屏顶部居中悬浮胶囊、跟随鼠标屏幕。
- **菜单栏与设置页**：手动刷新日志、单价同步状态与 `pricing.json` 覆盖、套餐自动识别展示。
- **分享卡片工坊**（`制作分享卡片...`）：自适应 / 方形 1:1 / 竖版 9:16 比例、中文 / English 切换、档位解锁逻辑、复制 / 保存 / 原生分享。

### 6. 官网（`website/`）校验

修改 `website/` 后，请运行与 `.github/workflows/ci.yml` 一致的检查：

```bash
for f in \
  website/public/index.html \
  website/public/favicon.svg \
  website/public/og-image.png \
  website/public/robots.txt \
  website/public/sitemap.xml \
  website/public/llms.txt \
  website/public/llms-full.txt \
  website/src/worker.js \
  website/wrangler.jsonc; do
  test -f "$f" || { echo "Missing $f"; exit 1; }
done
python3 -c 'import json, xml.etree.ElementTree as ET; json.load(open("website/wrangler.jsonc")); ET.parse("website/public/sitemap.xml"); print("wrangler.jsonc & sitemap.xml valid")'
```

如需本地预览 Cloudflare Worker：

```bash
cd website && npx wrangler dev
```

检查落地页、`/api/latest` 接口和 `/download` 直链下载是否正常。

---

## 如何提交 Issue

提交前请先：

1. 搜索已有的 Open / Closed Issue，避免重复反馈。
2. 查阅 [README.zh-CN.md](README.zh-CN.md)（或 [README.md](README.md)）中的常见问题。

随后根据场景选择对应的 Issue 模板：

- **问题反馈 / Bug Report**（`.github/ISSUE_TEMPLATE/bug_report.yml`）
  - 写明 TokenMeter 版本与安装方式（DMG 或源码编译）、macOS 版本与芯片架构（Apple Silicon / Intel）、显示器环境（内置刘海屏 / 外接屏）、复现步骤、预期行为与实际表现，并附上截图或**脱敏后**的 `--audit` 输出。
- **功能建议 / Feature Request**（`.github/ISSUE_TEMPLATE/feature_request.yml`）
  - 说明要解决的痛点、期望方案、涉及模块，并确认符合本地优先与零遥测原则。
- **适配新的 AI 工具日志 / New Log Parser**（`.github/ISSUE_TEMPLATE/parser_adapter.yml`）
  - 提供工具名称、本地日志路径与格式（SQLite / JSONL / `.jsonl.zst`）、一份最小化的**脱敏数据结构示例**（含模型名、输入/输出/缓存 Token、时间戳），以及去重或多工作区说明。

> **隐私与安全提醒**：切勿在公开 Issue 中粘贴原始对话日志、Prompt、API Key 或认证文件（如 `~/.codex/auth.json`、`~/.claude.json`）。若发现安全或隐私漏洞，请通过 GitHub Security Advisories 私密上报，不要直接提交公开 Issue。

---

## 如何提交 Pull Request

1. **大改动先沟通**：涉及重大架构调整、新日志解析器或新增依赖时，建议先开 Issue 讨论方案。
2. **从 `upstream/main` 切出职责单一的分支**：
   - `feat/<topic>` — 新功能或新解析器
   - `fix/<topic>` — 问题修复
   - `perf/<topic>` — 性能优化
   - `refactor/<topic>` — 不改变行为的重构
   - `docs/<topic>` — 文档更新
   - `chore/<topic>` — 构建脚本、CI 或日常维护
3. **遵循 Conventional Commits 提交规范**：
   - 示例：`feat: add parser for ...`、`fix: handle missing cache token field`、`perf: reduce cold scan allocations`、`docs: update local testing guide`、`chore: tweak CI cache key`。
4. **保持 PR 小而聚焦**：每个 PR 只解决一个问题，提交前同步并干净地 rebase / merge 最新的 `upstream/main`。
5. **完成本地测试**：按上方 [本地测试指南](#本地测试指南) 完成相应验证。
6. **向 `main` 分支发起 PR**，并按 [`.github/PULL_REQUEST_TEMPLATE.md`](.github/PULL_REQUEST_TEMPLATE.md) 填写：
   - 简要说明改了什么以及原因。
   - 关联对应 Issue（例如 `Closes #123`）。
   - 贴出本地测试验证结果。
   - 涉及 UI 改动时，附上前后对比截图或简短录屏。

### CI 与 Review 流程

所有面向 `main` 的 PR 都会自动触发 GitHub Actions CI（`.github/workflows/ci.yml`）：

- **`Build macOS App (Swift 5.10+)`** — 执行 release 打包（`TOKENMETER_ARCHIVE=1 ./scripts/build_app.sh`）并跑 `--audit` 冒烟测试。
- **`Verify Landing Page Assets`** — 校验 `website/` 必要资源、`wrangler.jsonc` 与 `sitemap.xml`。

两项检查均需通过后才可合并。针对 Review 意见请追加新提交修复；维护者通常采用 Squash 或 Rebase 方式合并。
