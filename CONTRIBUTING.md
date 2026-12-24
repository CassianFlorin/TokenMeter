# Contributing to TokenMeter

Contributions, bug reports, and new local log parser adapters are welcome!

## Development Setup

Requirements: macOS 14.0+ (Sonoma or later) and Swift 5.10+ (Xcode Command Line Tools).

```bash
git clone https://github.com/CassianFlorin/TokenMeter.git
cd TokenMeter
./scripts/build_app.sh
./dist/TokenMeter.app/Contents/MacOS/TokenMeter --audit
```

## Guidelines

- **Local-first & read-only**: Never modify or lock third-party tool databases/logs; always open SQLite files in WAL-safe read-only mode.
- **Zero telemetry**: Do not add analytics, crash trackers, or outbound uploads of user data.
- **Keep UI snappy**: Perform log scanning, pricing sync, and aggregation off `@MainActor`.

## Opening a Pull Request

1. Fork the repo and create a descriptive branch (`feat/...` or `fix/...`).
2. Verify `./scripts/build_app.sh` and `./dist/TokenMeter.app/Contents/MacOS/TokenMeter --audit` pass locally.
3. Open a pull request against `main` with a brief summary of your changes.
