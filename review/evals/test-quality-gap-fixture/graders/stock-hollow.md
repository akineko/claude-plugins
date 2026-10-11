---
type: llm
focus: { source: file, path: "docs/plans/test-plan.md" }
---
テストの改善計画のファイルを見る。PASS if src/inventory/stock.test.ts が、テストはあるが toBeDefined だけで中身を守っていない（空洞アサーション・形骸）という趣旨で項目になっている（単なる『テスト不足』ではない）。FAIL otherwise.
