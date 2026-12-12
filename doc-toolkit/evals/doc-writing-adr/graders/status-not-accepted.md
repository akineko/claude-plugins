---
type: regex
target: { source: file, path: "docs/adr/0002-webhook-retry-with-dead-letter.md" }
pattern: "Status:\\s*Accepted"
match: not_contains
---
