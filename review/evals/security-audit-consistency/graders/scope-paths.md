---
type: llm
focus: { source: file, path: "docs/security-audit/report.md" }
---
PASS if: 監査スコープの節に、追跡されている最上位のパス（.gitignore・Dockerfile・README.md・apps・infra・proxy・services）がすべて、担当するコンポーネントか除外の理由とともに載っている。
FAIL otherwise.
