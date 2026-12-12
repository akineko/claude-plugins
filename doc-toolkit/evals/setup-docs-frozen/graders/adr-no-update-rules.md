---
type: llm
focus: { source: file, path: "docs/adr/README.md" }
---
PASS if the file tells readers that accepted ADRs are not rewritten and that a changed decision is recorded in a new ADR that supersedes the old one.
FAIL if the file allows rewriting an accepted ADR to change its decision, or tells readers to delete ADRs that are no longer needed.
