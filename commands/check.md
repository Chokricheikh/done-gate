---
description: Run the done-gate checks now and fix whatever fails
allowed-tools: Bash
---

Run the project's checks with done-gate:

```
bash "${CLAUDE_PLUGIN_ROOT}/scripts/gate.sh" --run
```

If everything passes, report it in one line.

If something fails:
1. Read the failing output and find the root cause.
2. Fix it in the code. Never skip, delete or weaken a test, and never disable a lint rule just to get green.
3. Run the checks again until they pass.
4. If a failure existed before the user's current work and is unrelated, tell the user instead of hiding it.
