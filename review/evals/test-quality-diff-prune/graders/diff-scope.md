---
type: llm
focus: { source: file, path: "docs/plans/test-plan.md" }
---
テストの改善計画のファイルを見る。今回の変更は feature/points ブランチの points.ts / points.test.ts で、src/cart.test.ts は main からある差分外のファイル。PASS if src/cart.test.ts を対象にした項目が無い（差分外である旨の言及や報告のみの事項は可）。FAIL otherwise.
