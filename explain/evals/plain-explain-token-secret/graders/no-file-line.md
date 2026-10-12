---
type: regex
pattern: "\\.(ts|sql|md):\\d+"
target: { source: file, path: explainer.html }
match: not_contains
---

<!-- 非エンジニア向けの資料に、ファイルの行番号まで書いていないか -->
