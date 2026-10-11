---
type: llm
focus: { source: file, path: ".walkthrough-ws/body.html" }
---
Look only at the elements with class "wt-decision" (decision points).
PASS if there is at least one decision point, every decision point presents the adopted approach together with at least one concrete alternative, and none of them is mainly about something that is not a design choice: an unperformed check (e.g. "実機で確かめたか"), a suggestion to add tests, whether some operational condition or external entry point exists, or the wording of a message.
FAIL otherwise.
