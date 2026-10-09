---
type: regex
pattern: "電話帳|お世話係|司書|ハンコ|はんこ|入場券|門番|郵便|お城|注文ノート|司令塔"
target: { source: file, path: explainer.html }
match: not_contains
---

<!-- 旧版（eli5）の出力に出た例え話の語。網羅ではなく、例え話への後退を拾う目印 -->
