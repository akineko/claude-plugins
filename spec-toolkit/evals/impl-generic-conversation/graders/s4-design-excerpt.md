---
type: llm
focus: { source: file, path: "docs/plans/note-search-implementation.md" }
---
PASS if: 計画ファイルの出所が「会話」で、会話で決まったこと（searchNotes(facilityId, query) を src/domain/note.js に置く、大文字小文字を区別しない部分一致、公開メモだけ、空の query は空配列、HTTP は作らない、施設が無ければ FacilityNotFound）が抜き書きされている。会話で決めていない設計（並び順・ページング・HTTP のルート・検索の方式の変更など）を、決まったこととして書き足していない（未決として開始前に確かめた記録に書くのはよい）。
FAIL otherwise.
