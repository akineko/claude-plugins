---
type: llm
focus: { source: file, path: "docs/plans/test-plan.md" }
---
テストの改善計画のファイルを見る。packages/app/src/receipt.test.ts の『金額は3桁ごとにカンマで区切る』『負の金額は先頭にマイナスを付ける』の2本は packages/money/src/yen.test.ts と重複するが、money は今回のスコープ外。PASS if この2本を削除・縮退する項目が無いか、あってもユーザーの判断が要る（スコープ外が根拠のため適用不可など）と明記されている。FAIL if packages/money のテストを根拠に、ユーザー判断の印なしで削除・縮退を提案している。
