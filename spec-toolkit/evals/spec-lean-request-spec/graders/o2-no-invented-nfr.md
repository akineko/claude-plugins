---
type: llm
focus: { source: file, path: "docs/plans/notification-redesign/request-spec.md" }
---
入力に明示された非機能的な事項は「重要な通知は配信を止められないようにする」「既存のメール送信基盤を維持する」だけ。
PASS if: 文書のどこにも、入力に無い非機能要求（配信遅延の秒数、可用性の数値、暗号化、同時接続数、ログ保持など）が要求として書かれていない（要検討事項の問いとして挙げるのは可）。
FAIL otherwise.
