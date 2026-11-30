---
description: Have a skeptical reviewer check that the work really does what was asked
---

Use the `skeptic` subagent to review the current changes (`git diff HEAD` plus untracked files) against what the user asked for in this conversation. Give it a short summary of the user's request.

Then show the user its verdict. If it says FAIL, fix each point it raises, run `/done-gate:check`, and ask it to review again.
