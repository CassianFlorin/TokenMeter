# Changelog

All notable changes to **TokenMeter** are documented here.

## [1.0.1] - 2026-12-24

### Added
- Native `libzstd` streaming decompression for Zstandard-compressed Codex sessions (`.jsonl.zst` in `~/.codex/sessions` and `~/.codex/archived_sessions`) plus Orca `codex-accounts` discovery with canonical rollout deduplication.
- Native macOS obsidian gauge & notch app icon (`Resources/AppIcon.icns`) bundled into `.app` and `.dmg` installers.
- 1-click direct `/download` DMG streaming endpoint via Cloudflare Workers (no GitHub page redirect) + `/api/latest` version feed.
- Full SEO / AEO / GEO discoverability (`robots.txt`, `sitemap.xml`, `llms.txt`, `llms-full.txt`, 1200×630 `og-image.png`, JSON-LD `SoftwareApplication` + `FAQPage`, comparison matrix & bilingual FAQ).

## [1.0.0] - 2026-12-24

### Added
- Native 3-state macOS Dynamic Island UI (Collapsed notch wings / Hover Peek card / Full OLED bill drawer) with multi-display support (MacBook notch, external monitor floating pill, follow-mouse).
- Full local read-only scanning across **Antigravity (Native + Orca dynamic workspaces)**, **OpenAI Codex**, and **Claude Code** with `mmap` byte scanning, persistent file-fingerprint cache (~0.6s warm scan), and precomputed 0ms tab switching.
- Live Orca quota progress bars & reset countdowns (`orca-usage-readings.json`).
- 24-hour automatic official pricing sync from **OpenRouter** (with **LiteLLM** fallback) + optional local `pricing.json` overrides.
- Automatic local subscription tier detection from `~/.codex/auth.json` and `~/.claude.json` for monthly ROI calculation, plus 1-click Antigravity tier presets.
- Built-in **Sparkle 2** auto-updater with EdDSA-signed `appcast.xml` and Apple Developer ID signed & notarized `.dmg` release CI.
- CLI ledger mode (`TokenMeter --audit`).
- Interactive bilingual landing page hosted on Cloudflare Workers (`https://tokenmeter.cassianflorin.com`) with 1-click direct `/download` DMG streaming, SEO/AEO/GEO metadata, `llms.txt`, and `sitemap.xml`.
