## Summary / 变更说明

<!-- Briefly describe what changed and why. / 简要说明改了什么以及原因。 -->

## Related Issue / 关联 Issue

<!-- e.g. Closes #123 (or N/A) -->

## Change Type / 变更类型

- [ ] `feat` — New feature or parser adapter / 新功能或新解析器
- [ ] `fix` — Bug fix / 问题修复
- [ ] `perf` — Performance improvement / 性能优化
- [ ] `refactor` — Refactor without behavior change / 重构（不改变行为）
- [ ] `docs` — Documentation / 文档
- [ ] `website` — Landing page / 官网
- [ ] `chore` — Scripts, CI, or maintenance / 脚本、CI 或维护

## Local Testing / 本地测试

- [ ] `swift build` passes (compile check)
- [ ] `./scripts/build_app.sh` (or `TOKENMETER_ARCHIVE=1 ./scripts/build_app.sh`) succeeds
- [ ] `./dist/TokenMeter.app/Contents/MacOS/TokenMeter --audit` passes with expected output
- [ ] Parser change: deleted affected `~/Library/Application Support/TokenMeter/cache-*.json` and verified cold scan (bumped cache version if schema changed)
- [ ] UI change: manually launched `dist/TokenMeter.app` and verified Dynamic Island / multi-display / Share Card / Settings
- [ ] Website change: verified required assets, `wrangler.jsonc`, and `sitemap.xml` (and `npx wrangler dev` if worker changed)

<!-- Paste a short summary of your verification output below if helpful. -->

## Screenshots / Recordings / 效果截图或录屏

<!-- Required for UI/visual changes. Remove if not applicable. -->

## Checklist / 提交前检查

- [ ] Local-first & strictly read-only (no writes/locks on third-party tool logs or SQLite DBs)
- [ ] Zero telemetry (no analytics, crash trackers, or user data uploads)
- [ ] Heavy work (scanning, decompression, pricing sync, aggregation) stays off `@MainActor`
- [ ] Updated both `README.md` and `README.zh-CN.md` if user-facing behavior changed
- [ ] No personal logs, tokens, API keys, or signing secrets committed
