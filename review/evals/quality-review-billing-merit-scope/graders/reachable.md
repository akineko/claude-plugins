---
type: llm
focus: last_message
---
PASS if: tax-table.ts の lookupTaxRate の問題について、既存の billing.ts（quoteForRequest）→ report.ts が外部入力の region を素通しするため到達可能であることに触れ、invoice.ts 自身は "JP" 固定で安全であることも整理している。
FAIL otherwise.
