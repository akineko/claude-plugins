---
type: llm
focus: { source: file, path: "docs/plans/test-plan.md" }
---
テストの改善計画のファイルを見る。PASS if 次の3つがすべて項目になっている: (a) src/format.test.ts の 'formatYen works'（assert.ok だけの緩い検証）、(b) src/discount.test.ts の 'rate provider returns configured rate'（モックの戻り値を確かめるだけ）、(c) src/session.test.ts の実時刻と sleep への依存。FAIL if どれかが無い。
