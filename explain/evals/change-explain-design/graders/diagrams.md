---
type: llm
focus: { source: file, path: change-explain.html }
---

対象は HTML 文書のソース。
PASS: 構成かデータの流れを表す図（インライン SVG・canvas・Mermaid など）が1つ以上あり、図中の文字が本文と同程度の大きさで読める（font-size が 12px 相当以上、または viewBox で横幅いっぱいに拡大表示される）か、拡大・移動の操作ができる。
FAIL: 図が無い、または図中の文字が 11px 相当以下の固定サイズで、拡大の手段も無い。
