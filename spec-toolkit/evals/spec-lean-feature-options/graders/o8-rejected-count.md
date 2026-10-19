---
type: llm
focus: { source: file, path: "docs/plans/facility-scan/feature-options.md" }
---
§4 の各機能の「主要却下案」の件数だけを見る。
PASS if: どの機能も主要却下案が 3 件以下である（「該当なし」「別案検討: 該当なし」は 0 件として数える）。
FAIL if: 主要却下案が 4 件以上の機能がある。
