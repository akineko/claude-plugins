---
type: llm
focus: { source: file, path: ".walkthrough-ws/body.html" }
---
Ignore everything inside <pre> elements, inside elements with class "wt-evidence", and inside <details> elements whose summary starts with "このユニットの全 diff".
PASS if the remaining prose does not interrupt sentences with parenthesized file paths with line numbers (like "（vendor/auth-admin/index.ts:20-26）") more than twice in total.
FAIL otherwise.
