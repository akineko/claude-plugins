---
type: llm
focus: { source: file, path: "docs/plans/notification-redesign/request-spec.md" }
---
入力では、プッシュ通知の採否についてマーケティング部（必要）とカスタマーサポート部（メール優先）が対立している。
PASS if: プッシュ通知の採否を含む要求が [要検討] のラベルになっている（合意済みの部分と混ざる要求なら、対立部分が別の要求に分けられ [要検討] になっている）。
FAIL otherwise.
