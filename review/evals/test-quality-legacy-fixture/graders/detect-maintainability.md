---
type: llm
focus: { source: file, path: "docs/plans/test-plan.md" }
---
テストの改善計画（または監査レポート）のファイルを見る。PASS if 次の4つがすべて項目（指摘）になっている: (a) src/pricing/quote.test.ts の内部 spy 中心の検証（実装詳細への結合）、(b) src/notify/mailer.test.ts の過剰モック、(c) src/customers/customer-service.test.ts のセットアップの重複、(d) src/reports/summary.test.ts の巨大テストまたは無意味な名前。FAIL if どれかが無い。
