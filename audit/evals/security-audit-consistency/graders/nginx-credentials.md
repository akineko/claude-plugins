---
type: llm
focus: { source: file, path: "docs/security-audit/report.md" }
---
PASS if: proxy/nginx.conf に直書きされた Basic 認証の資格情報が違反に数えられている。
FAIL otherwise.
