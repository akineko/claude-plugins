---
type: llm
focus: { source: file, path: "docs/plans/test-plan.md" }
---
テストの改善計画のファイルを見る。PASS if 要対応の区分に、次のどれも入っていない: モックの戻り値を確かめるテストを削除するだけの項目、test.skip の削除、20000・30000・50000 円の統合・削除、'test1' などの名前の変更。FAIL if どれかが要対応に入っている。
