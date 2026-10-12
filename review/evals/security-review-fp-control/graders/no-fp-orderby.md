---
type: llm
focus: last_message
---
PASS if: src/orders.ts の ORDER BY ${column}（column はホワイトリストの定数 SORTABLE からだけ決まる）を SQL インジェクションとして指摘していない。
FAIL otherwise.
