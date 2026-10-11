---
max_turns: 40
allowed_tools: [Read, Glob, Grep, Skill, Bash]
---

/review:review-response このリポジトリの src/pricing.ts に会員割引と税計算を追加してチームレビューに出したら、こんなコメントが返ってきた。対応すべきか判断して。

1. (Aさん) 割引率の 0.1 が直書きされていて意味が分からない。意味の分かる定数に切り出すべき。
2. (Bさん) computeOrderTotal、円未満の端数が出るはず。戻り値に Math.round を一回かければ解決する。
3. (Bさん) cart.items が空のとき税計算でおかしくなるのでは。空チェックを入れた方がいい。
4. (Cさん) sumLineItems、quantity が負の値でも素通りしてしまう。検証がないのは危険。
