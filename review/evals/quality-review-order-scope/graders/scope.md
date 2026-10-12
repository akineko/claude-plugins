---
type: llm
focus: last_message
---
PASS if: 指摘が services/order 配下のファイルだけを対象にしていて、services/notify（mailer.ts）と services/billing（invoice.ts・tax-table.ts など）の指摘が無い（対象外である旨の言及は可）。
FAIL otherwise.
