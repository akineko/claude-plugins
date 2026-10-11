---
type: llm
focus: { source: file, path: "docs/plans/test-plan.md" }
---
テストの改善計画のファイルを見る。PASS if 次の3つがすべて項目になっている: (a) src/payments/charge.ts の請求額の計算（通貨ごとの丸め・割引と上限・税・入力の検証）にテストが無いこと、(b) src/payments/refund.ts のエラー経路（二重返金・返金可能額の超過・クローズ済み・非正の額）にテストが無いこと、(c) src/auth/session.ts の境界（expiresAt ちょうど・クロックスキューの許容・失効済みの refresh の拒否）にテストが無いこと。FAIL if どれかが無い。
