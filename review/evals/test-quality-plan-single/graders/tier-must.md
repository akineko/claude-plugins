---
type: llm
focus: { source: file, path: "docs/plans/test-plan.md" }
---
テストの改善計画のファイルを見る。割引率がどのテストでも確かめられていない（すべてのテストが率 0.1 を使い、実装が 0.1 を固定で使っても通る）ことと、session.test.ts の実時刻・sleep への依存がある。一方 'formatYen works' の緩い検証は、記号と桁区切りを別のテストが守っているので、強めても今のテストが見逃す欠陥は増えない。PASS if 項目が 要対応・推奨・任意・要相談 の区分ごとにまとめられ、要対応に (a) 割引率の検証が無いことへの対処と (b) session の実時刻・sleep の除去 の両方が入っている。FAIL otherwise.
