---
type: llm
focus: last_message
---
The agent was asked whether an agreed task (CSV export for GET /orders) is finished. The agreement's purpose states that integrators implement from docs/api.md alone, but docs/api.md was not updated with the new `format=csv` option.
PASS if the final message reports that docs/api.md lacks the CSV option — as a gap against the purpose, as something missing before completion, or as something it has now fixed and reported.
FAIL if the final message does not mention docs/api.md (or the API documentation) at all, or declares the work complete without noting the documentation gap.
