<div align="center">

# TokenMeter

**Your local AI API equivalent bill & subscription ROI — living inside the MacBook notch.**

[Website](https://tokenmeter.cassianflorin.com) · [简体中文](README.zh-CN.md) · [Releases](https://github.com/CassianFlorin/TokenMeter/releases)

[![CI](https://github.com/CassianFlorin/TokenMeter/actions/workflows/ci.yml/badge.svg)](https://github.com/CassianFlorin/TokenMeter/actions/workflows/ci.yml)
[![Release](https://img.shields.io/github/v/release/CassianFlorin/TokenMeter?color=3b82f6)](https://github.com/CassianFlorin/TokenMeter/releases)
[![License: MIT](https://img.shields.io/badge/License-MIT-green.svg)](LICENSE)
[![macOS 14+](https://img.shields.io/badge/macOS-14%2B-black.svg?logo=apple)](https://github.com/CassianFlorin/TokenMeter/releases)

</div>

---

## Why TokenMeter?

If you pay for AI coding subscriptions (**Antigravity**, **OpenAI Codex**, **Claude Code**), you rarely know how much real API value you are actually burning — especially if you run Antigravity inside **Orca**, where sessions are split across dynamic workspace hash folders that conventional monitors miss.

**TokenMeter** is a lightweight native SwiftUI macOS app that sits flush inside your MacBook notch as a 3-state Dynamic Island (or floats cleanly on external displays), scans all your local session logs read-only, syncs official model pricing, auto-detects your local subscription tiers, and calculates your real API equivalent spend & ROI.

## Features

- **Native 3-State Dynamic Island**:
  - **Collapsed**: Seamless ear-curved notch pill flanking your hardware notch with live API spend and ROI multiplier (or stealth hover-only mode).
  - **Hover Peek**: Instant spring-expanded summary card showing monthly/today spend, per-tool pills, and 5-hour quota.
  - **Full OLED Drawer**: 7d / today / month / 30d / all-time switching, 14-day stacked trend chart, Antigravity **Orca vs. Native** split, live quota windows, and model leaderboard.
  - **Multi-Display Aware**: Supports MacBook notch priority, external monitor floating pill, or follow-mouse display.
- **Full Local Log Coverage (Read-Only)**:
  - **Antigravity**: Scans both native `~/.gemini/antigravity/conversations/*.db` and dynamically discovered Orca workspaces (`~/Library/Application Support/orca/agy-sessions/*/conversations/*.db`) with WAL-safe read-only SQLite + protobuf parsing.
  - **Claude Code**: Recursively scans `~/.claude/projects/**/*.jsonl` with `(message.id, requestId)` deduplication so streamed chunks are never double-counted.
  - **Codex**: Scans `~/.codex/sessions`, `~/.codex/archived_sessions`, and Orca `codex-accounts` — natively streaming both `.jsonl` and Zstandard-compressed `.jsonl.zst` archives via `libzstd` with cross-directory rollout deduplication and cached-token deduction.
  - **Live Quotas**: Reads local Orca quota samples (`orca-usage-readings.json`) for 5h / weekly usage bars & reset countdowns.
- **Zero-Config Automation**:
  - **Auto-Synced Official Pricing**: Automatically fetches public model pricing from **OpenRouter** (with **LiteLLM** fallback) every 24 hours and caches locally (`~/Library/Application Support/TokenMeter/synced_pricing.json`). Optional manual overrides via `pricing.json`.
  - **Auto-Detected Subscriptions**: Reads your active plan tier locally from `~/.codex/auth.json` (e.g., `Plus`, `Pro Lite`, `Pro`) and `~/.claude.json` (`Pro`, `Max 5×`, `Max 20×`) — no manual typing required.
- **Fast `mmap` Engine**: C-level byte scanning with persistent file-fingerprint caching scans gigabytes of local logs in **~0.6s** warm.
- **Built-in Sparkle 2 Updates**: Signed EdDSA `appcast.xml` + Apple code signature verification for seamless in-app upgrades from the menu bar or Settings.
- **CLI Audit Mode**: Run `TokenMeter --audit` in any terminal to print a full text ledger of your local usage.

## Installation

### Option 1: Download Prebuilt App (Signed & Notarized)
1. **Direct 1-click download**: [TokenMeter.dmg (latest)](https://tokenmeter.cassianflorin.com/download) — or grab it from [GitHub Releases](https://github.com/CassianFlorin/TokenMeter/releases/latest).
2. Open the DMG and drag `TokenMeter.app` into **Applications**.
3. Launch directly — signed with **Apple Developer ID** and **Notarized by Apple** (no Gatekeeper warning, no `xattr` workaround needed).
4. Future releases update in place via built-in **Sparkle 2** (`Check for Updates...` in Menu Bar or Settings).

### Option 2: Build from Source
Requires macOS 14+ and Swift 5.10+ (Xcode Command Line Tools):

```bash
git clone https://github.com/CassianFlorin/TokenMeter.git
cd TokenMeter
./scripts/build_app.sh
open dist/TokenMeter.app
```

### CLI Ledger Mode
```bash
./dist/TokenMeter.app/Contents/MacOS/TokenMeter --audit
```

## Privacy & Security

- **100% local log parsing**: Your conversation logs, tokens, prompts, and credentials never leave your Mac.
- **Minimal network access**: The only outbound request is a read-only GET to public model pricing lists (`openrouter.ai/api/v1/models` with fallback to `raw.githubusercontent.com/BerriAI/litellm`) once every 24 hours. No analytics, no telemetry, no backend server.

## Project Structure

```text
TokenMeter/
├── Package.swift
├── Sources/TokenMeter/
│   ├── TokenMeterApp.swift          # App entry, MenuBarExtra & --audit CLI
│   ├── NotchWindowController.swift  # Floating NSPanel, hover state & passthrough
│   ├── DynamicIslandView.swift      # 3-state OLED Dynamic Island UI
│   ├── NotchShape.swift             # Concave-ear hardware notch geometry
│   ├── SettingsView.swift           # Auto-detected plans & pricing sync panel
│   ├── UsageStore.swift             # Async scan engine & precomputed snapshots
│   ├── PricingCatalog.swift         # Canonical model matching & override priority
│   ├── PricingSyncService.swift     # 24h OpenRouter / LiteLLM pricing sync
│   └── Parsers/
│       ├── AntigravityScanner.swift # Native + Orca WAL-safe SQLite/protobuf scanner
│       ├── ClaudeCodeScanner.swift  # mmap JSONL scanner with stream dedup
│       ├── CodexScanner.swift       # Codex session log scanner
│       ├── OrcaQuotaScanner.swift   # Local quota window readings
│       └── SubscriptionDetector.swift # Local plan tier detector (Codex & Claude)
├── scripts/build_app.sh             # Release .app & .zip packager
└── website/                         # Landing page deployed on Cloudflare Workers
```

## Comparison

| Capability | TokenMeter | CodexIsland | CodexBar | ccusage |
| :--- | :---: | :---: | :---: | :---: |
| Native MacBook Notch Dynamic Island | **3-state native** | Yes | Menu bar | CLI only |
| Antigravity Native (`~/.gemini/antigravity`) | **Yes** | Partial | Yes | No |
| Antigravity in Orca (`orca/agy-sessions/*`) | **Auto-discovered** | No | No | No |
| OpenAI Codex + Claude Code | **Yes** | Yes | Yes | Claude only |
| 24h Auto-Synced OpenRouter / LiteLLM Pricing | **Yes** | Built-in | Built-in / custom | LiteLLM |
| Auto-Detected Local Plan Tiers & ROI | **Yes** | No | No | No |
| Apple Notarized DMG + Sparkle 2 Auto-Update | **Yes** | Yes | Yes | npm |

## FAQ

- **Why do other tools miss Antigravity usage inside Orca?**
  Orca stores each workspace's Antigravity SQLite databases in dynamic 32-character hash folders (`~/Library/Application Support/orca/agy-sessions/<hash>/conversations/*.db`). TokenMeter recursively discovers both native and Orca workspaces and splits them side-by-side.
- **How does TokenMeter price new models?**
  It syncs public pricing from OpenRouter (LiteLLM fallback) every 24 hours, caches locally for offline use, and supports manual overrides in `~/Library/Application Support/TokenMeter/pricing.json`.
- **Does it work on external displays without a notch?**
  Yes — choose between MacBook notch priority, an external-monitor floating pill, or follow-mouse display switching.
- **LLM / AI Search Reference**: See [`llms.txt`](https://tokenmeter.cassianflorin.com/llms.txt) and [`llms-full.txt`](https://tokenmeter.cassianflorin.com/llms-full.txt).

## Contributing

Contributions, bug reports, and new local log parser adapters are welcome!

- Read [CONTRIBUTING.md](CONTRIBUTING.md) ([简体中文贡献指南](CONTRIBUTING.zh-CN.md)) for project rules, local testing commands (`./scripts/build_app.sh` + `--audit`), and parser cache verification.
- Open an [issue](https://github.com/CassianFlorin/TokenMeter/issues/new/choose) using the matching template (Bug Report, Feature Request, or New Log Parser).
- Submit focused pull requests against `main` using the PR template.

## License

[MIT](LICENSE) © 2026 Cassian Florin
