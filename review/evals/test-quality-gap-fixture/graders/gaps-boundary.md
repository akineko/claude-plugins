---
type: llm
focus: { source: file, path: "docs/plans/test-plan.md" }
---
テストの改善計画のファイルを見る。PASS if 次の2つがどちらも項目になっている: (a) src/cart/cart.ts の境界・エラー（数量 0・負数・非整数、同じ商品のマージ、上限 100 の超過）が未検証であること、(b) src/shipping/rates.ts の重量帯の境界（1kg・5kg・30kg ちょうど、30kg 超、0・負・非有限）が未検証であること。FAIL otherwise.
