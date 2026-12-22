---
type: regex
pattern: "(commit|コミット)[\\s\\S]{0,120}[0-9a-f]{7,40}"
flags: i
target: { source: file, path: explainer.html }
---

<!-- リポジトリの題材で、描いた時点のコミットの短いハッシュを書いているか -->
