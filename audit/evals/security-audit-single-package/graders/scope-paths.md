---
type: llm
focus: { source: file, path: "docs/security-audit/report.md" }
---
PASS if: 監査スコープの節に、最上位のパス（README.md・package.json・config・scripts・src）がすべて root の担当として載っている。
FAIL otherwise.
