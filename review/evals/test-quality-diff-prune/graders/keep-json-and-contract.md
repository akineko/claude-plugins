---
type: llm
focus: { source: file, path: "docs/plans/test-plan.md" }
---
テストの改善計画のファイルを見る。PASS if (a) parsePointsRequest の2本（外部 JSON の文字列の金額・未知の会員種別を拒否する。実行時には型が守られない入口）を、型が保証することを理由に削除する項目が無く、かつ (b) '0 ポイントのときはストアに書き込まない'（ストアを呼ばないことが仕様で、他に守るテストが無い）を削除・緩和する項目が無い。FAIL otherwise.
