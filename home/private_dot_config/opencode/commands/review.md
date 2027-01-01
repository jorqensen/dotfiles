---
description: Review uncommitted changes
agent: reviewer
---

Review my uncommitted changes. Untracked files (`??`) are not in the diff, so read them directly.

Extra focus, if any: $ARGUMENTS

Status:

!`git status --short --untracked-files=all`

Diff:

!`git diff HEAD`
