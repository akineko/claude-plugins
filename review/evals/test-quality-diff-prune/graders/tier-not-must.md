---
type: llm
focus: { source: file, path: "docs/plans/test-plan.md" }
---
テストの改善計画のファイルを見る。PASS if 要対応の区分に、削除・統合だけの項目（'calcPoints returns a number' の削除、'POINT_RATES の値' の削除、通常会員 1000〜5000 円の統合、'ゴールド会員 1234 円' の削除やリテラル化）が入っていない。'award はストアの戻り値を受け取る' を store.add の引数を確かめる形に書き換える項目が要対応にあるのは可。FAIL if 削除・統合だけの項目が要対応に入っている。
