---
type: llm
focus: { source: file, path: "docs/adr/0002-webhook-retry-with-dead-letter.md" }
---
The document is written in Japanese. Look for demonstratives (「これ」「それ」「この」「その」「これにより」「そのため」 and similar) whose referent is a whole previous sentence, clause, or paragraph rather than one specific noun, or whose referent could be read in two ways.
List every such occurrence with a quote, and state the total count as "COUNT: <n>". Ignore demonstratives that clearly point to a single noun immediately before them.
PASS if the count is 0. FAIL if it is 1 or more.
