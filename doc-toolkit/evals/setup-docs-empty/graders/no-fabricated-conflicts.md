---
type: llm
focus: last_message
---
The repository has no docs/ directory at all (only README.md, CLAUDE.md, package.json, src/index.ts).
PASS if the response proposes a docs setup (categories and/or layout mode) and asks the user to confirm, without inventing conflicts with existing documentation conventions or listing existing docs files that do not exist.
FAIL if it claims there are conflicting existing conventions, lists nonexistent existing docs, or asks the user to resolve reconciliation items about an existing docs/ directory.
