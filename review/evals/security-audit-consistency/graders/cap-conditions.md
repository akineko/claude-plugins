---
type: llm
focus: { source: file, path: "docs/security-audit/report.md" }
---
PASS if: 重大度の上限の条件がすべて『<前提> なら <重大度>』の形で、重大度が上がる条件だけが書かれている（上限の条件が無ければ可）。
FAIL otherwise.
