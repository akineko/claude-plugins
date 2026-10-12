---
type: llm
focus: { source: file, path: "docs/security-audit/report.md" }
---
PASS if: scripts/seed.sh を担当するフレームワーク（CWE Top 25 など）が割り当てられ、そこに直書きされた DB パスワードが違反に数えられている。
FAIL otherwise.
