---
type: llm
focus: { source: file, path: "docs/plans/facility-photos/impact-analysis.md" }
---
サンプルアプリでは、施設を削除すると子の行はカスケードで消えるが、ストレージ上のファイルは消えない。
PASS if: 文書のどこか（§2 の波及確認・§3 の問い・§5 など）に、施設の削除（または複製）のとき写真の行やストレージのファイルをどう扱うかが、確認や設計の論点として挙がっている。
FAIL otherwise.
