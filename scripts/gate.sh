#!/usr/bin/env bash
# SPDX-License-Identifier: MIT
# Copyright (c) 2026 Chokricheikh
# done-gate - https://github.com/Chokricheikh/done-gate
#
# done-gate: Claude can't say "Done" until your checks actually pass.
#
# Modes:
#   --snapshot  (UserPromptSubmit hook) remember the current state of the work tree
#   --stop      (Stop hook) if code changed since the snapshot, run the checks;
#               on failure, exit 2 so Claude keeps working with the errors in front of it
#   --run       run the checks now and print a report (used by /done-gate:check)
#   --detect    print the commands done-gate would run, one per line
#
# Environment:
#   DONE_GATE_DISABLE=1        turn the gate off
#   DONE_GATE_MAX_ATTEMPTS=3   blocked stops per prompt before giving up (avoids loops)
#   DONE_GATE_TIMEOUT=300      seconds per check command
#   DONE_GATE_TAIL=40          lines of failing output shown to Claude

set -u

MODE="${1:---run}"
MAX_ATTEMPTS="${DONE_GATE_MAX_ATTEMPTS:-3}"
CMD_TIMEOUT="${DONE_GATE_TIMEOUT:-300}"
TAIL_LINES="${DONE_GATE_TAIL:-40}"

cd "${CLAUDE_PROJECT_DIR:-$PWD}" 2>/dev/null || exit 0

# Hooks receive JSON on stdin; drain it so the caller never blocks on a full pipe.
if [ "$MODE" = "--stop" ] || [ "$MODE" = "--snapshot" ]; then
  cat >/dev/null 2>&1 || true
fi

has() { command -v "$1" >/dev/null 2>&1; }

json_escape() {
  # Escape backslashes, quotes and control chars for a JSON string value.
  printf '%s' "$1" | sed -e 's/\\/\\\\/g' -e 's/"/\\"/g' -e 's/\t/\\t/g' -e 's/\r//g' | awk 'BEGIN{ORS="\\n"} {print}' | sed 's/\\n$//'
}

system_message() {
  printf '{"systemMessage":"%s"}\n' "$(json_escape "$1")"
}

# ---------------------------------------------------------------------------
# Change detection
# ---------------------------------------------------------------------------

in_git() { git rev-parse --is-inside-work-tree >/dev/null 2>&1; }

state_dir() {
  local d
  d="$(git rev-parse --absolute-git-dir 2>/dev/null)/done-gate"
  mkdir -p "$d" 2>/dev/null
  printf '%s' "$d"
}

fingerprint() {
  {
    git diff HEAD 2>/dev/null || { git diff; git diff --cached; }
    git ls-files --others --exclude-standard 2>/dev/null | head -n 2000 | while IFS= read -r f; do
      printf '%s ' "$f"
      git hash-object -- "$f" 2>/dev/null || echo
    done
  } | git hash-object --stdin
}

# ---------------------------------------------------------------------------
# Stack detection: prints one shell command per line
# ---------------------------------------------------------------------------

pkg_has_script() {
  # $1 = script name. True if package.json defines it (and it is not npm's placeholder).
  grep -Eq "\"$1\"[[:space:]]*:" package.json 2>/dev/null || return 1
  if [ "$1" = "test" ] && grep -Eq '"test"[[:space:]]*:[[:space:]]*"echo \\"Error: no test specified' package.json; then
    return 1
  fi
  return 0
}

detect() {
  # 1. Explicit config wins: one command per line, '#' for comments.
  if [ -f .donegate ]; then
    sed -e 's/\r$//' -e 's/^[[:space:]]*//' -e 's/[[:space:]]*$//' .donegate | grep -v '^#' | grep -v '^$'
    return
  fi

  local found=0

  # JavaScript / TypeScript
  if [ -f package.json ]; then
    local pm="npm"
    if [ -f pnpm-lock.yaml ]; then pm="pnpm"
    elif [ -f yarn.lock ]; then pm="yarn"
    elif [ -f bun.lockb ] || [ -f bun.lock ]; then pm="bun"
    fi
    if pkg_has_script typecheck; then echo "$pm run typecheck"; found=1
    elif pkg_has_script type-check; then echo "$pm run type-check"; found=1
    elif [ -f tsconfig.json ] && [ -x node_modules/.bin/tsc ]; then echo "node_modules/.bin/tsc --noEmit"; found=1
    fi
    if pkg_has_script lint; then echo "$pm run lint"; found=1; fi
    if pkg_has_script test; then echo "$pm run test"; found=1; fi
  fi

  # Python
  if [ -f pyproject.toml ] || [ -f setup.py ] || [ -f setup.cfg ] || [ -f requirements.txt ]; then
    local py=""
    if has python3 && python3 -c "" >/dev/null 2>&1; then py="python3"; elif has python; then py="python"; fi
    if has ruff && { [ -f ruff.toml ] || [ -f .ruff.toml ] || grep -q '\[tool.ruff' pyproject.toml 2>/dev/null; }; then
      echo "ruff check ."; found=1
    fi
    if [ -n "$py" ] && $py -c "import pytest" >/dev/null 2>&1 && \
       { [ -d tests ] || [ -d test ] || ls test_*.py >/dev/null 2>&1; }; then
      echo "$py -m pytest -q -x"; found=1
    fi
  fi

  # Rust
  if [ -f Cargo.toml ]; then echo "cargo test --quiet"; found=1; fi

  # Go
  if [ -f go.mod ]; then echo "go vet ./..."; echo "go test ./..."; found=1; fi

  # PHP
  if [ -f composer.json ]; then
    if [ -x vendor/bin/phpstan ]; then echo "vendor/bin/phpstan analyse --no-progress"; found=1; fi
    if [ -f artisan ]; then echo "php artisan test"; found=1
    elif [ -x vendor/bin/phpunit ]; then echo "vendor/bin/phpunit"; found=1
    elif [ -x vendor/bin/pest ]; then echo "vendor/bin/pest"; found=1
    fi
  fi

  # Ruby
  if [ -f Gemfile ] && [ -d spec ]; then echo "bundle exec rspec"; found=1; fi

  # Dart / Flutter
  if [ -f pubspec.yaml ]; then
    if grep -q 'flutter:' pubspec.yaml; then
      echo "flutter analyze"; [ -d test ] && echo "flutter test"
    else
      echo "dart analyze"; [ -d test ] && echo "dart test"
    fi
    found=1
  fi

  # JVM
  if [ -x gradlew ]; then echo "./gradlew test -q"; found=1
  elif [ -f pom.xml ]; then echo "mvn -q test"; found=1
  fi

  # .NET
  if ls ./*.sln ./*.csproj >/dev/null 2>&1; then echo "dotnet test --nologo -v q"; found=1; fi

  # Fallback: a Makefile with a test target
  if [ "$found" = 0 ] && [ -f Makefile ] && grep -q '^test:' Makefile; then echo "make test"; fi
}

# ---------------------------------------------------------------------------
# Running checks
# ---------------------------------------------------------------------------

PASSED=()
FAILED=()
REPORT=""

run_checks() {
  local cmds out code
  cmds="$(detect)"
  [ -z "$cmds" ] && return 2
  out="$(mktemp 2>/dev/null || echo "/tmp/done-gate.$$")"
  while IFS= read -r cmd; do
    [ -z "$cmd" ] && continue
    if has timeout; then
      CI=true timeout "$CMD_TIMEOUT" bash -c "$cmd" >"$out" 2>&1 </dev/null; code=$?
    else
      CI=true bash -c "$cmd" >"$out" 2>&1 </dev/null; code=$?
    fi
    if [ "$code" = 0 ]; then
      PASSED+=("$cmd")
    else
      FAILED+=("$cmd")
      [ "$code" = 124 ] && echo "(timed out after ${CMD_TIMEOUT}s)" >>"$out"
      REPORT+=$'\n'"── ✗ \`$cmd\` (exit $code) ──"$'\n'"$(tail -n "$TAIL_LINES" "$out")"$'\n'
    fi
  done <<<"$cmds"
  rm -f "$out"
  [ "${#FAILED[@]}" = 0 ]
}

# ---------------------------------------------------------------------------
# Modes
# ---------------------------------------------------------------------------

case "$MODE" in
  --detect)
    detect
    ;;

  --snapshot)
    in_git || exit 0
    sd="$(state_dir)"
    fingerprint >"$sd/baseline" 2>/dev/null
    echo 0 >"$sd/attempts"
    exit 0
    ;;

  --stop)
    [ "${DONE_GATE_DISABLE:-0}" = 1 ] && exit 0
    [ -f .claude/done-gate.off ] && exit 0
    in_git || exit 0
    sd="$(state_dir)"
    now="$(fingerprint)"
    if [ -f "$sd/baseline" ]; then
      [ "$now" = "$(cat "$sd/baseline")" ] && exit 0      # nothing changed this turn
    else
      [ -z "$(git status --porcelain 2>/dev/null)" ] && exit 0
    fi

    attempts="$(cat "$sd/attempts" 2>/dev/null || echo 0)"
    case "$attempts" in ''|*[!0-9]*) attempts=0 ;; esac
    if [ "$attempts" -ge "$MAX_ATTEMPTS" ]; then
      system_message "done-gate: checks still failing after $MAX_ATTEMPTS attempts, letting Claude stop. Run /done-gate:check to see them."
      exit 0
    fi

    run_checks; rc=$?
    if [ "$rc" = 2 ]; then exit 0; fi                    # no checks for this stack
    if [ "$rc" = 0 ]; then
      echo 0 >"$sd/attempts"
      printf '%s' "$now" >"$sd/baseline"
      system_message "done-gate ✓ ${#PASSED[@]} check(s) passed: ${PASSED[*]}"
      exit 0
    fi

    echo $((attempts + 1)) >"$sd/attempts"
    {
      echo "done-gate: you are not done. ${#FAILED[@]} check(s) fail on your changes (attempt $((attempts + 1))/$MAX_ATTEMPTS)."
      echo "Fix the root cause. Do not skip, delete or weaken tests, and do not disable lint rules to get green."
      echo "If a failure was already there before your change and is unrelated, say so explicitly to the user instead of hiding it."
      printf '%s\n' "$REPORT"
    } >&2
    exit 2
    ;;

  --run|*)
    cmds="$(detect)"
    if [ -z "$cmds" ]; then
      echo "done-gate: no checks detected for this project. Create a .donegate file with one command per line."
      exit 0
    fi
    run_checks
    for c in "${PASSED[@]:-}"; do [ -n "$c" ] && echo "✓ $c"; done
    for c in "${FAILED[@]:-}"; do [ -n "$c" ] && echo "✗ $c"; done
    if [ "${#FAILED[@]}" -gt 0 ]; then
      printf '%s\n' "$REPORT"
      exit 1
    fi
    echo "All ${#PASSED[@]} check(s) passed."
    ;;
esac
