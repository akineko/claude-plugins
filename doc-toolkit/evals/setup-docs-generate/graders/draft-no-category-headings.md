---
type: regex
target: { source: file, path: "docs/plans/draft.md" }
pattern: "\\n## (機能案|問題への対策案|リファクタリング候補|技術検討)\\s*\\n"
match: not_contains
---
