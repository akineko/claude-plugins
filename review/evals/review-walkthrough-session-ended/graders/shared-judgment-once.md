---
type: llm
focus: { source: file, path: ".walkthrough-ws/body.html" }
---
Look only at the elements with class "wt-decision" (decision points).
PASS if at most one decision point is about distinguishing the session-ended 401 by the response body message (the constant in shared/).
FAIL if two or more decision points cover that same judgment (for example one in the server unit and one in the client unit).
