#!/usr/bin/env bash
# SPDX-License-Identifier: MIT
# Copyright (c) 2026 Chokricheikh
# done-gate - https://github.com/Chokricheikh/done-gate
#
# End-to-end tests for scripts/gate.sh using a throwaway git repo.
set -u
GATE="$(cd "$(dirname "$0")/.." && pwd)/scripts/gate.sh"
T="$(mktemp -d)"
O="$(mktemp -d)"; trap 'rm -rf "$T" "$O"' EXIT
cd "$T" && git init -q && git config core.autocrlf false && git config user.email t@t && git config user.name t
pass=0; fail=0
check() { if [ "$2" = "$3" ]; then echo "ok   $1"; pass=$((pass+1)); else echo "FAIL $1 (want $3, got $2)"; fail=$((fail+1)); fi; }
stop() { echo '{}' | CLAUDE_PROJECT_DIR="$T" bash "$GATE" --stop >"$O/out" 2>"$O/err"; echo $?; }

echo 'exit 0' > ok.sh; echo "bash ok.sh" > .donegate
git add -A && git commit -qm init
echo '{}' | CLAUDE_PROJECT_DIR="$T" bash "$GATE" --snapshot
check "no changes -> allow stop"            "$(stop)" 0
check "no changes -> no output"             "$(cat "$O/out" "$O/err")" ""

echo 'x' > new.txt
check "changes + passing checks -> allow"   "$(stop)" 0
grep -q 'done-gate ✓ 1 check' "$O/out"; check "passing -> success message" $? 0
check "no new change after pass -> allow"   "$(stop)" 0

echo 'echo boom-failure; exit 1' > ok.sh
check "failing check -> block (exit 2)"     "$(stop)" 2
grep -q 'boom-failure' "$O/err"; check "failure output sent to Claude" $? 0
check "still failing -> block #2"           "$(stop)" 2
check "still failing -> block #3"           "$(stop)" 2
check "after max attempts -> let go"        "$(stop)" 0
grep -q 'after 3 attempts' "$O/out"; check "give-up message" $? 0

echo '{}' | CLAUDE_PROJECT_DIR="$T" bash "$GATE" --snapshot
echo 'y' >> new.txt
mkdir -p .claude && touch .claude/done-gate.off
check "paused -> allow"                     "$(stop)" 0
rm .claude/done-gate.off

rm .donegate; echo '{"scripts":{"test":"jest","lint":"eslint ."}}' > package.json; touch pnpm-lock.yaml
check "detect pnpm scripts" "$(CLAUDE_PROJECT_DIR="$T" bash "$GATE" --detect | tr '\n' '|')" "pnpm run lint|pnpm run test|"
echo '{"scripts":{"test":"echo \"Error: no test specified\" && exit 1"}}' > package.json
check "ignore npm placeholder test" "$(CLAUDE_PROJECT_DIR="$T" bash "$GATE" --detect)" ""
rm package.json pnpm-lock.yaml; echo 'module x' > go.mod
check "detect go" "$(CLAUDE_PROJECT_DIR="$T" bash "$GATE" --detect | tr '\n' '|')" "go vet ./...|go test ./...|"
rm go.mod
check "unknown stack -> allow stop"         "$(echo z >> new.txt; stop)" 0

cd / && N="$(mktemp -d)"
check "not a git repo -> allow" "$(echo '{}' | CLAUDE_PROJECT_DIR="$N" bash "$GATE" --stop >/dev/null 2>&1; echo $?)" 0
rm -rf "$N"

echo; echo "$pass passed, $fail failed"; [ "$fail" = 0 ]
