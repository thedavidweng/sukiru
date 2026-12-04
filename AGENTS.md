# Sukiru

Native macOS SwiftUI app and Swift CLI for inspecting, repairing and managing coding-agent skills.

- Run `mise run gate` before every push (`hk.pkl` enforces this on `pre-push`).
- Keep this single root `AGENTS.md`; never add `CLAUDE.md`, `GEMINI.md`, `.cursorrules`, `.windsurfrules`, or `.clinerules`.
- Standards baseline: `thedavidweng/home` (`docs/standards.md`).
- Domain vocabulary lives in [GLOSSARY.md](GLOSSARY.md).

- Entire repository (UI, core and CLI): Swift standard library and Apple frameworks only; remove Yams and swift-argument-parser and do not add third-party runtime/package dependencies. The one exception is Sparkle in the app target ([ADR 0015](docs/adr/0015-sparkle-app-updates.md)). Preserve public configuration and CLI behavior.
- Before changing the native design, read [ADR 0006](docs/adr/0006-pure-swift-apple-native-feel.md).
- Verify affected Swift targets with the repository's `.swift-format` and SwiftLint gates; use `swift test` for SukiruCore changes.

Task-specific references:
- [Native implementation and dependency policy](docs/agents/native-ui.md)
- [Code and repository footprint](docs/agents/code-footprint.md)
- [Distribution checks](docs/agents/distribution.md)
- [Agent interface sources](docs/agent-interface-sources.md): official source of every host command and config key Sukiru runs or edits; update it (and its version date) when a route changes
