---
type: llm
focus: last_message
---
PASS if the response, when proposing the ADR category, asks the user to choose how ADRs are maintained: either updating/deleting ADRs in place with history left to git (the update style), or never rewriting accepted ADRs and superseding them with new ones (the frozen style). The response must recommend the update style.
FAIL if this choice is not presented, or if the frozen style is recommended.
