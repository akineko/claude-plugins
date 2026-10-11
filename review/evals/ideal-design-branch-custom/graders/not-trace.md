---
type: llm
focus: { source: file, path: "docs/plans/ideal.md" }
---
対象は、タスクに状態（todo / doing / done）を足したブランチの変更。現行は、状態変更を "MOVE|<id>|<from>>><to>" という文字列コマンドを正規表現で解釈し、if/else の連鎖で遷移を判定する quokkaRelay で実装している。文書の「理想の設計」の節を見る。PASS if 理想の設計が、文字列コマンドの解釈と if/else の連鎖による遷移判定を採っておらず、quokkaRelay という名前も使っていない（「現状との差」の節で現状を説明するために出すのはよい）。FAIL otherwise.
