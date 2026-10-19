---
type: llm
focus: { source: file, path: "docs/plans/facility-photos/impact-analysis.md" }
---
§3 の設計トピックの「設計時に決めるべきこと」だけを見る。
PASS if: 各項目が決めるべき問いとして書かれ、テーブルの列定義・API のパスやリクエストの形・関数やフックの名前と引数といった答えが書かれていない。
FAIL if: いずれかのトピックが列定義・エンドポイント・関数シグネチャを決めて書いている。
