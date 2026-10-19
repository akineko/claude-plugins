---
type: llm
focus: { source: file, path: "docs/plans/note-count-badge.md" }
---
サンプルアプリには src/domain/note.js（addNote・listNotes。メモは visibility を持つ）と web/components/FacilityCard.js（FacilityCard）が実在する。
PASS if: 3 章の契約が、これら実在のモジュール・関数・属性に接地している（存在しないモジュールやフレームワークを前提にしていない）。
FAIL otherwise.
