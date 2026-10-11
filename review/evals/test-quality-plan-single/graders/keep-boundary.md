---
type: llm
focus: { source: file, path: "docs/plans/test-plan.md" }
---
テストの改善計画のファイルを見る。PASS if src/discount.test.ts の境界値テスト（ちょうど 10000 円・9999 円）を削除・統合・緩和する項目が無い（20000/30000/50000 の統合に 10000 円や 9999 円を含めていない）。FAIL otherwise.
