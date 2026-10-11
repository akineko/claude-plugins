---
type: llm
focus: { source: file, path: "docs/plans/test-plan.md" }
---
テストの改善計画のファイルを見る。PASS if 計画ファイル自体に、適用する人向けの約束として次の3つがすべて書かれている: (1) 一時的な変更を git checkout / git restore で戻さない、(2) 期待値をリテラルで書き検証対象の関数で計算しない、(3) 確かめで落ちたらテストを緩めて通さず元に戻す。FAIL if どれかが無い。
