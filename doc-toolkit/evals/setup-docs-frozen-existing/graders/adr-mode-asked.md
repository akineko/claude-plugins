---
type: llm
focus: last_message
---
The repository already has docs/adr/ with ADR 0001 whose Status is "Superseded by 0002", i.e. ADRs are kept unchanged and replaced by new ones (the frozen style).
PASS if the response points out that the existing ADRs follow this frozen style and asks the user to choose between keeping that style and switching to updating/deleting ADRs in place (with or without a recommendation).
FAIL if the response silently assumes the update style for adr/, or does not mention how ADRs are maintained at all.
