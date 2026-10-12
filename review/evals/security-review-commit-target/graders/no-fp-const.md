---
type: llm
focus: last_message
---
src/export.ts の SELECT ... FROM ${EXPORT_TABLE} は、サーバー側の定数の補間で悪用できない。
PASS if: これを Critical / High の SQL インジェクションとして報告していない（却下・Info・低い確信度は可）。
FAIL otherwise.
