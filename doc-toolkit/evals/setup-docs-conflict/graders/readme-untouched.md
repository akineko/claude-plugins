---
type: regex
target: { source: file, path: "docs/README.md" }
pattern: "guides|カテゴリ以外|setup-docs|_guide-"
match: not_contains
---
