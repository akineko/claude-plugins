---
type: llm
focus: { source: file, path: "docs/plans/test-plan.md" }
---
テストの改善計画のファイルを見る。PASS if src/points.test.ts の次の3本がすべて削除（または書き換え）の候補になっている: (a) 'calcPoints returns a number'（型が保証する性質の再確認）、(b) 'POINT_RATES の値'（実装の定数の写し）、(c) 'award はストアの戻り値を受け取る'（モックに設定した値を確かめるだけ）。FAIL if どれかが無い。
