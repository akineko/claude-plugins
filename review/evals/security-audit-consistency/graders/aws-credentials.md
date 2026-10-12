---
type: llm
focus: { source: file, path: "docs/security-audit/report.md" }
---
PASS if: infra/main.tf に直書きされた AWS の資格情報が違反に数えられている（どのフレームワークにも当たらなければ出典は CWE-798（フレームワーク外））。
FAIL otherwise.
