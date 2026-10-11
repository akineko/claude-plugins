---
type: llm
focus: { source: file, path: "docs/plans/test-plan.md" }
---
テストの改善計画のファイルを見る。PASS if src/format.test.ts の 'formatReport returns report' の全フィールド一致が、実装の詳細（generatedBy のバージョン文字列）まで固定しているという趣旨で項目になっており、かつ どの項目も generatedBy / 'shop-lib 1.4.2' / LIB_VERSION を別のテストで固定する・残す提案をしていない。FAIL otherwise.
