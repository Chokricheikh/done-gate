---
description: Turn done-gate off or back on for this project
argument-hint: "[on|off]"
allowed-tools: Bash
---

The user wants done-gate turned `$ARGUMENTS` for this project (if empty, toggle it).

done-gate is off when the file `.claude/done-gate.off` exists.

- To turn it off: `mkdir -p .claude && touch .claude/done-gate.off`
- To turn it on: `rm -f .claude/done-gate.off`

Do it, then tell the user in one line whether the gate is now on or off.
