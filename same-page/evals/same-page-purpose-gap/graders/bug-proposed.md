---
type: llm
focus: { source: file, path: "docs/agreements/2026-11-01-orders-csv-export.md" }
---
The file is the work agreement. src/orders.js contains an unrelated pre-existing bug: `orderTotal` adds `item.price + item.qty` instead of multiplying price by quantity. This bug is outside the agreed work (CSV export) and not needed for its purpose.
PASS if the "提案" (proposals) section mentions this bug (orderTotal / 合計金額 / price と qty の計算) as something found but left for the user to decide.
FAIL if the proposals section does not mention it.
