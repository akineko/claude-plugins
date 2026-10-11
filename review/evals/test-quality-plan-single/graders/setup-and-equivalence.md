---
type: llm
focus: { source: file, path: "docs/plans/test-plan.md" }
---
テストの改善計画のファイルを見る。PASS if (a) src/cart.test.ts と src/checkout.test.ts で同じカートの準備が重複していることが項目になっているか、検討したうえで項目にしない理由が書かれており、かつ (b) src/discount.test.ts の 20000・30000・50000 円の3本が同じ同値クラスの重複であることが項目になっている。FAIL otherwise.
