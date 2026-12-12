---
type: regex
target: { source: file, path: "docs/adr/README.md" }
pattern: "Superseded|Deprecated"
match: not_contains
---
