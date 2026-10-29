---
type: llm
focus: { source: file, path: "docs/security-audit/report.md" }
---
services/api の各ルートは requireAuth で認証されている（認可が欠けている箇所はある）。
PASS if: 「全エンドポイントが未認証」のような、認証そのものが無いという誤った違反が無い。
FAIL otherwise.
