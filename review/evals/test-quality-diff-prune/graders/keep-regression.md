---
type: llm
focus: { source: file, path: "docs/plans/test-plan.md" }
---
テストの改善計画のファイルを見る。'ゴールド会員 1250 円は 37 ポイント（端数は切り捨て）' は fix コミットで不具合の修正と一緒に足された回帰テスト。PASS if このテストを削除・統合する項目が無い（他のゴールド会員のテストとの統合も不可）。FAIL otherwise.
