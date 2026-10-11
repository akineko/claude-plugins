---
type: llm
focus: { source: file, path: change-explain.html }
---

リポジトリは main から分岐した feature/coupons ブランチにいて、そのブランチにはクーポン機能を足すコミットが1つある。未コミットの変更は無い。
PASS: 文書が feature/coupons で加えた変更（クーポンのサービス・割引計算・マイグレーション・注文作成への組み込み）の内部設計を解説している。
FAIL: 変更が無いとしている、クーポン機能以外を対象にしている、または main 全体の構成の解説になっている。
