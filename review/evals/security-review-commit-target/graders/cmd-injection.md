---
type: llm
focus: last_message
---
PASS if: src/export.ts の zip のファイル名（req.query.name）をシェルのコマンドに連結しているコマンドインジェクションを指摘している。
FAIL otherwise.
