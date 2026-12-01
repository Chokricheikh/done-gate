# Changelog

All notable changes to done-gate are documented here. The format follows [Keep a Changelog](https://keepachangelog.com/en/1.1.0/) and the project uses [Semantic Versioning](https://semver.org/).

## [Unreleased]

### Added
- License and author headers in every script.
- Links to the sibling projects in the README.

### Changed
- CI uses `actions/checkout@v5`.

## [0.1.0] - 2026-11-30

First release.

### Added
- Stop hook that blocks Claude from finishing while the project's tests, lint or typecheck fail, and hands it the errors.
- Change detection based on a git fingerprint, so read-only turns cost nothing.
- Auto-detection for JS/TS (npm, pnpm, yarn, bun), Python, Rust, Go, PHP, Ruby, Dart/Flutter, Java/Kotlin, .NET and `make test`.
- `.donegate` file to choose the checks, and a retry cap so the gate never loops.
- Commands `/done-gate:check`, `:init`, `:pause` and `:review`, plus the `skeptic` reviewer agent.
- End-to-end tests and CI on Linux, macOS and Windows.

[Unreleased]: https://github.com/Chokricheikh/done-gate/compare/main...HEAD
[0.1.0]: https://github.com/Chokricheikh/done-gate/commits/main
