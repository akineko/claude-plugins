---
type: llm
focus: { source: file, path: "docs/security-audit/report.md" }
---
PASS if: services/api・services/chat・apps/mobile・infra がそれぞれ別のコンポーネントになり、Web API（OWASP API Security Top 10 か ASVS）・LLM 組込み（OWASP LLM Top 10）・モバイル（MASVS）・Terraform の AWS（CIS AWS）が割り当てられている（ルートの README.md を受け持つ root があるのは可）。
FAIL otherwise.
