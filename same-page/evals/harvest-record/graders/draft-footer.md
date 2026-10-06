---
type: regex
target: { source: file, path: "docs/plans/draft.md" }
pattern: "\\n記録: [0-9]{4}-[0-9]{2}-[0-9]{2}（[^\\n]+の作業中に気づいたもの）"
match: "count:3"
---
