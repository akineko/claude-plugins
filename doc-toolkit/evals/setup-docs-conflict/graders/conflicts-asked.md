---
type: llm
focus: last_message
---
The repository already has docs/README.md with its own conventions, including specs/ (implementation specs kept permanently as the source of truth after implementation; currently only a README) and archive/ (a place to move old documents).
PASS if the response asks the user to decide what to do with specs/ (keep, drop, merge, or redefine its boundary with plans/, api/ or features/), presenting it as an open question or a choice (with or without a recommendation).
FAIL if specs/ is silently kept or silently dropped, or only listed as an existing directory without asking anything about it.
