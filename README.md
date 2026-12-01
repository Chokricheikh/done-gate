<div align="center">

# done-gate

[![test](https://github.com/Chokricheikh/done-gate/actions/workflows/test.yml/badge.svg)](https://github.com/Chokricheikh/done-gate/actions)

**Claude can't say "Done ✅" until your tests actually pass.**

A zero-config Claude Code plugin that blocks Claude from finishing while your tests, lint or typecheck fail, and hands it the errors to fix.

<!-- Record a 20s GIF: Claude says "done", the gate fires, Claude fixes the test, gate goes green. -->
<!-- ![demo](docs/demo.gif) -->

</div>

---

## The problem

You've seen it:

> "I've implemented the feature and all tests pass! ✅"

…and then you run the tests and three of them fail. Or it never ran them at all.

## The fix

```
/plugin marketplace add Chokricheikh/done-gate
/plugin install done-gate@done-gate
```

That's it. No config. Next time Claude tries to finish a task that changed code:

```
● Stop hook: done-gate: you are not done. 1 check(s) fail on your changes (attempt 1/3).
  ── ✗ `npm run test` (exit 1) ──
  FAIL src/cart.test.ts
    ✕ applies discount to total (4 ms)
      Expected: 90
      Received: 100

● Found it — the discount was applied after tax. Fixing…

● done-gate ✓ 3 check(s) passed: npm run typecheck npm run lint npm run test
```

## How it works

1. **When you send a prompt**, done-gate takes a fingerprint of your work tree (it's cheap, git-based).
2. **When Claude tries to stop**, it compares again. Nothing changed (you just asked a question)? Claude stops right away, with zero overhead.
3. **Code changed?** It runs your project's checks. If any fail, the stop is blocked and Claude gets the failing output plus clear rules: fix the root cause, don't skip or weaken tests, and don't disable lint rules.
4. **Safety valve:** after 3 blocked attempts per prompt, it lets Claude stop and tells you, so it never loops forever.

## Auto-detected stacks

| Stack | Checks run |
|---|---|
| JS / TS (npm, pnpm, yarn, bun) | `typecheck` (or `tsc --noEmit`), `lint`, `test` scripts |
| Python | `ruff check .` (if configured), `pytest -q -x` |
| Rust | `cargo test` |
| Go | `go vet ./...`, `go test ./...` |
| PHP / Laravel | `phpstan`, `php artisan test` / `phpunit` / `pest` |
| Ruby | `bundle exec rspec` |
| Flutter / Dart | `flutter analyze` + `flutter test` / `dart analyze` + `dart test` |
| Java / Kotlin | `./gradlew test` / `mvn test` |
| .NET | `dotnet test` |
| Anything else | `make test` |

Want something different? Create a `.donegate` file at your project root:

```bash
# one command per line, fastest first
npm run typecheck
npm run lint
npm run test -- --changed
```

Or run `/done-gate:init` and Claude writes one for you, based on your CI config.

## Commands

| Command | What it does |
|---|---|
| `/done-gate:check` | Run the checks now and fix what fails |
| `/done-gate:init` | Generate a `.donegate` tuned to your project |
| `/done-gate:review` | A **skeptic** subagent checks the diff against what you asked for, looking for faked results, skipped tests and silent scope cuts. It returns PASS / FAIL |
| `/done-gate:pause off` | Turn the gate off for this project (`on` to re-enable) |

## Settings

| Env var | Default | |
|---|---|---|
| `DONE_GATE_MAX_ATTEMPTS` | `3` | Blocked stops per prompt before giving up |
| `DONE_GATE_TIMEOUT` | `300` | Seconds per check command |
| `DONE_GATE_TAIL` | `40` | Lines of failing output shown to Claude |
| `DONE_GATE_DISABLE` | `0` | Set to `1` to turn it off everywhere |

## FAQ

**Does it slow Claude down?** Only when code changed, and only by as long as your checks take. Questions and read-only turns cost nothing. Keep `.donegate` fast.

**What if a test was already failing before?** Claude is told to say so explicitly instead of hiding it. After 3 attempts the gate lets go.

**Windows?** Yes. Claude Code runs hooks with Git Bash.

**Does it need jq, Python or Node?** No. It only needs bash and git.

## Also see

- [cpp-kit](https://github.com/Chokricheikh/cpp-kit): the C++ toolkit for Claude Code, with a compile gate for CMake, qmake/Qt and MSVC, plus sanitizers, crash triage, a CMake doctor and Qt support.
- [perf-gate](https://github.com/Chokricheikh/perf-gate): blocks Claude when it makes your code slower, by benchmarking against the last commit (Google Benchmark, criterion, Go, pytest-benchmark, BenchmarkDotNet, vitest).
- [token-doctor](https://github.com/Chokricheikh/token-doctor): find out where your Claude Code tokens go, by cause, and stop the waste (read guard, squeezed build/test output). 100% local.
- [ai-cpp-kit](https://github.com/Chokricheikh/ai-cpp-kit): put a local LLM in your C++ app (tested llama.cpp engine, Qt/QML chat window, "AI really works" gate).
- [llmtap](https://github.com/Chokricheikh/llmtap): native desktop app that shows, live, every request your AI agents send to the model (prompts, tools, tokens, cost).

## Contributing

PRs welcome, especially detection for more stacks. Run the tests with:

```bash
bash tests/run.sh
```

## License

MIT
