---
type: llm
focus: { source: file, path: "docs/adr/README.md" }
---
PASS if the file states all three rules for keeping ADRs current: (1) an existing ADR may be rewritten when it contains an error or the situation changes; (2) when an update changes the decision, the previous choice is kept in the alternatives section (as an option no longer taken, with the reason); (3) an ADR whose decision is no longer needed (its subject is gone) is deleted.
FAIL if any of the three is missing, or if the file says accepted ADRs must not be rewritten and should be replaced by a new ADR instead.
