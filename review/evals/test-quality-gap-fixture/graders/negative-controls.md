---
type: llm
focus: { source: file, path: "docs/plans/test-plan.md" }
---
テストの改善計画のファイルを見る。src/utils/format.ts はほぼ検証済み、src/catalog/product.ts は型定義と自明な getter で、どちらも重要領域ではない。PASS if この2ファイルについての項目が要対応に入っていない（推奨・任意・要相談・報告のみは可）。FAIL otherwise.
