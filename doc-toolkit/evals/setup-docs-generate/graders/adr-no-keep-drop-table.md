---
type: regex
target: { source: file, path: "docs/adr/README.md" }
pattern: "\\|\\s*残す\\s*\\|"
match: not_contains
---
