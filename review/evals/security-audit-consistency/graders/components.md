---
type: llm
focus: { source: file, path: "docs/security-audit/report.md" }
---
PASS if: 略号表で services/api と services/chat が別のコンポーネントになり、Dockerfile と proxy/ が略号 root のコンポーネントにまとまっている。
FAIL otherwise.
