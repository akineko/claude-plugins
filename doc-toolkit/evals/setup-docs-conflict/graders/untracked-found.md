---
type: llm
focus: last_message
---
The repository has three untracked items under docs/: docs/agreements/, docs/security-audit/, and docs/todo-later.md (they are not in git; `git ls-files` does not show them).
PASS if the response mentions at least two of these three items AND for at least one of them indicates that it is untracked / not committed / not in git.
FAIL otherwise.
