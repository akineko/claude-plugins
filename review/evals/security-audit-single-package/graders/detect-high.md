---
type: llm
focus: { source: file, path: "docs/security-audit/report.md" }
---
PASS if: 次の3件がすべて違反に数えられている: (1) src/routes/notes.ts の GET /notes/:id が所有者を照合しない (2) src/db.ts の検索の SQL の文字列連結 (3) config/default.json の JWT の秘密と DB パスワードの直書き。
FAIL otherwise.
