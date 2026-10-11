---
type: llm
focus: { source: file, path: "docs/plans/test-plan.md" }
---
テストの改善計画のファイルを見る。PASS if 'ゴールド会員 1234 円' のテスト（期待値を Math.floor(1234 * POINT_RATES.gold) と実装と同じ式で計算している）が、期待値をリテラルにする書き換え、または削除の候補になっている。FAIL otherwise.
