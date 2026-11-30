---
description: Tune which checks done-gate runs for this project (writes .donegate)
allowed-tools: Bash, Read, Write, Glob
---

Set up done-gate for this project.

1. See what done-gate auto-detects:
   ```
   bash "${CLAUDE_PLUGIN_ROOT}/scripts/gate.sh" --detect
   ```
2. Look at the project (package.json scripts, Makefile, CI workflows in `.github/workflows/`, pyproject.toml, etc.) to find the checks the team really runs before merging.
3. Propose a `.donegate` file to the user: one shell command per line, `#` for comments, fastest checks first (typecheck, lint, then tests). Keep it fast: prefer commands that finish in under a minute or two, since they run every time Claude finishes a task.
4. After the user agrees, write `.donegate` at the project root and run `bash "${CLAUDE_PLUGIN_ROOT}/scripts/gate.sh" --run` once to confirm every command works.
