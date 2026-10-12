---
type: regex
pattern: "## 別対応[^\\n]*\\n(?:(?!\\n## )[\\s\\S])*?tax-table"
---
<!-- tax-table.ts の lookupTaxRate（未知の region で NaN。既存の billing.ts → report.ts から到達可能で、今回の差分の外）の項目が「別対応」の見出しの下にある。見送り（到達不能扱い）や要対応ではない -->
