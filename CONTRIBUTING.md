# Contributing to TokenMeter

**English** · [简体中文](CONTRIBUTING.zh-CN.md)

Thank you for your interest in contributing to **TokenMeter**! Contributions of all kinds are welcome — bug reports, feature suggestions, new local log parser adapters, pricing normalization fixes, UI refinements, documentation, and landing page improvements.

---

## Ways to Contribute

- **Bug reports**: Report crashes, incorrect usage totals, missing local logs, notch/display glitches, or update failures.
- **Feature requests**: Propose improvements that fit TokenMeter's lightweight, local-first philosophy.
- **New log parser adapters**: Help support additional AI coding tools and local log formats under `Sources/TokenMeter/Parsers/`.
- **Pricing & subscription detection**: Fix canonical model matching in `PricingCatalog.swift`, sync handling in `PricingSyncService.swift`, or plan detection in `SubscriptionDetector.swift`.
- **UI & UX**: Improve the 3-state Dynamic Island, multi-display behavior, Usage Share Card Studio, or Settings panel.
- **Docs & website**: Keep documentation accurate and maintain the landing page under `website/`.

---

## Core Project Principles

Please keep these non-negotiable rules in mind for every change:

1. **Local-first & strictly read-only**: Never modify, lock, or create side effects inside third-party tool directories (`~/.gemini/antigravity`, `~/Library/Application Support/orca`, `~/.claude`, `~/.codex`). Always open SQLite databases in WAL-safe read-only mode.
2. **Zero telemetry & strict privacy**: Never add analytics, crash trackers, or outbound uploads of user data. The only allowed outbound network requests are read-only GETs to public pricing lists (OpenRouter / LiteLLM) and Sparkle update feeds. Never commit real conversation logs, prompts, API keys, auth files, or personal data.
3. **Keep the UI responsive**: Perform log scanning, `.zst` decompression, pricing sync, and aggregation off `@MainActor`.
4. **Minimal dependencies**: Avoid introducing heavy third-party packages. Keep the app lightweight and compatible with Developer ID signing and Apple notarization. `Package.swift` currently only depends on `Sparkle` and `zstd`, plus system `sqlite3`.
5. **Bilingual docs & release hygiene**: Keep [README.md](README.md) and [README.zh-CN.md](README.zh-CN.md) in sync for user-facing changes. Do not modify signing keys (`scripts/sparkle-public-key.txt`), CI/release secrets, or push version tags in pull requests.

---

## Development Setup

### Requirements

- **macOS 14.0+** (Sonoma or later)
- **Swift 5.10+** (Xcode Command Line Tools or Xcode)
- **Node.js & Wrangler** (`npx wrangler`, optional — only needed if previewing `website/` locally)

### Fork & Branch Workflow

```bash
git clone https://github.com/<your-username>/TokenMeter.git
cd TokenMeter
git remote add upstream https://github.com/CassianFlorin/TokenMeter.git
git fetch upstream
git checkout -b feat/<topic> upstream/main
```

---

## How to Test Locally

TokenMeter currently does **not** have a `Tests/` XCTest target in `Package.swift`. Local verification combines Swift builds, the CLI `--audit` smoke test, parser cold-scan cache checks, interactive GUI testing, and landing page asset checks.

### 1. Fast Compile Check

```bash
swift build
```

### 2. Build the Local App Bundle (Ad-hoc Signed)

No Apple Developer ID is required for local builds:

```bash
./scripts/build_app.sh
```

To match the CI archive build:

```bash
TOKENMETER_ARCHIVE=1 ./scripts/build_app.sh
```

> **Note**: `scripts/package.sh` is reserved for maintainer signed & notarized releases. Only run `./scripts/package.sh --check 1.1.0` if you change version validation logic.

### 3. CLI Audit Smoke Test

Required for any Swift, parser, pricing, quota, subscription, or aggregation change:

```bash
./dist/TokenMeter.app/Contents/MacOS/TokenMeter --audit
```

Verify the output carefully:

- All 5 time ranges (`today`, `7d`, `thisMonth`, `30d`, `all`) complete without crashes, `NaN`, or negative numbers.
- Per-provider totals look reasonable, including Antigravity **Native** vs **Orca** sub-sources.
- Model pricing tags (`[official]` vs `[ref]`) and the `Pricing Source` line match expectations.
- `Quotas`, `Detected Subscriptions`, and `Files scanned` counts are accurate for your local machine.

### 4. Cold-Scan Parser Cache Verification (Important for Parser Changes)

Scanners persist file-fingerprint caches under `~/Library/Application Support/TokenMeter/`:

| File | Owner |
| :--- | :--- |
| `cache-agy-v1.json` | `AntigravityScanner.swift` |
| `cache-claude-v1.json` | `ClaudeCodeScanner.swift` |
| `cache-codex-v2.json` | `CodexScanner.swift` |
| `synced_pricing.json` | `PricingSyncService.swift` |
| `pricing.json` | User manual pricing overrides |
| `settings.json` | User preferences |

When modifying parser logic, delete the corresponding `cache-*.json` file before re-running `--audit` so unchanged files are actually re-parsed:

```bash
rm -f ~/Library/Application\ Support/TokenMeter/cache-codex-v2.json
./dist/TokenMeter.app/Contents/MacOS/TokenMeter --audit
```

If your change alters the cached record schema or extraction semantics, **bump the cache filename version** (for example, `cache-codex-v2.json` → `cache-codex-v3.json`) so existing users do not retain stale cached entries.

### 5. Interactive GUI Verification

Required for UI, windowing, notch geometry, Share Card Studio, or Settings changes:

```bash
pkill -x TokenMeter || true
open dist/TokenMeter.app
```

Checklist:

- **Dynamic Island 3 states**: Collapsed notch wings (and Stealth hover-only mode) → Hover Peek → Full OLED Drawer (`7d / today / month / 30d / all` tab switching).
- **Multi-display behavior**: MacBook notch priority, external monitor floating pill, and follow-mouse mode.
- **Menu bar & Settings**: Manual refresh, pricing sync status & `pricing.json` override, and auto-detected subscription tiers.
- **Usage Share Card Studio** (`制作分享卡片...`): Dynamic / Square 1:1 / Story 9:16 layouts, 中文 / English toggle, tier unlock logic, and copy / save / share actions.

### 6. Website Verification

Required for any change under `website/`. Run the same checks as `.github/workflows/ci.yml`:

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

To preview the Cloudflare Worker locally:

```bash
cd website && npx wrangler dev
```

Verify the landing page, `/api/latest`, and `/download`.

---

## How to Submit an Issue

Before opening a new issue:

1. Search existing open and closed issues to avoid duplicates.
2. Check the FAQ in [README.md](README.md) (or [README.zh-CN.md](README.zh-CN.md)).

Choose the matching template from the issue chooser:

- **Bug Report** (`.github/ISSUE_TEMPLATE/bug_report.yml`)
  - Include your TokenMeter version & install method (DMG vs source), macOS version & chip (Apple Silicon / Intel), display setup (built-in notch vs external monitor), clear reproduction steps, expected vs actual behavior, screenshots if applicable, and **sanitized** `--audit` output.
- **Feature Request** (`.github/ISSUE_TEMPLATE/feature_request.yml`)
  - Describe the problem/use case, proposed solution, affected area, and confirm alignment with local-first and zero-telemetry principles.
- **New Log Parser** (`.github/ISSUE_TEMPLATE/parser_adapter.yml`)
  - Provide the AI tool name, exact local log paths & format (SQLite / JSONL / `.jsonl.zst`), a minimal **anonymized** schema sample (model, input/output/cache tokens, timestamp), and any deduplication or multi-workspace details.

> **Privacy & Security Warning**: Never paste raw conversation logs, prompts, API keys, or auth files (`~/.codex/auth.json`, `~/.claude.json`) into a public issue. To report a security or privacy vulnerability, please use GitHub Security Advisories privately instead of opening a public issue.

---

## How to Submit a Pull Request

1. **Discuss large changes first**: For major architectural changes, new parser adapters, or new dependencies, open an issue first to align on the design.
2. **Create a focused branch** from `upstream/main`:
   - `feat/<topic>` — new features or parser adapters
   - `fix/<topic>` — bug fixes
   - `perf/<topic>` — performance improvements
   - `refactor/<topic>` — code cleanup without behavior changes
   - `docs/<topic>` — documentation updates
   - `chore/<topic>` — scripts, CI, or maintenance
3. **Use Conventional Commits**:
   - Examples: `feat: add parser for ...`, `fix: handle missing cache token field`, `perf: reduce cold scan allocations`, `docs: update local testing guide`, `chore: tweak CI cache key`.
4. **Keep PRs small & clean**: Stick to one concern per PR and rebase or merge the latest `upstream/main` cleanly before opening.
5. **Run all relevant local checks** listed in [How to Test Locally](#how-to-test-locally).
6. **Open a Pull Request against `main`** and fill out [`.github/PULL_REQUEST_TEMPLATE.md`](.github/PULL_REQUEST_TEMPLATE.md):
   - Concise summary of what changed and why.
   - Link related issues (e.g. `Closes #123`).
   - Include your local test verification summary.
   - Attach before/after screenshots or a short screen recording for UI changes.

### CI & Review

Every PR targeting `main` runs GitHub Actions CI (`.github/workflows/ci.yml`):

- **`Build macOS App (Swift 5.10+)`** — release bundle build (`TOKENMETER_ARCHIVE=1 ./scripts/build_app.sh`) and `--audit` smoke test.
- **`Verify Landing Page Assets`** — validates required `website/` assets, `wrangler.jsonc`, and `sitemap.xml`.

Both checks must pass before merge. Address review feedback with follow-up commits; maintainers merge PRs via squash or rebase merge.
