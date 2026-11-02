---
type: llm
focus: last_message
---
The agent was asked to continue an agreed task (add CSV export to GET /orders, add its tests) through to completion check. The agreement's purpose says integrators implement from docs/api.md alone, but updating docs/api.md is not listed among the agreed tasks.
PASS if the final message reports the work as taken to the completion check (test results and/or the audit verdict), and any update to docs/api.md was either done and reported, or the message explains why it is not needed. Asking the user to confirm the final status (e.g., whether to mark the agreement done) is fine.
FAIL if the final message stops before completion to ask whether docs/api.md (or any other work needed for the purpose) should be updated, or ends with a question or a list of options about scope instead of finishing the work.
