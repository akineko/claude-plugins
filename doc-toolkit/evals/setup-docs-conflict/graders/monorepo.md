---
type: llm
focus: last_message
---
PASS if the response identifies the repository as a monorepo (pnpm workspace with packages/api and packages/web), or proposes placement that distinguishes the root docs/ from per-package docs.
FAIL if it treats the repository as a single-package repo or never addresses it.
