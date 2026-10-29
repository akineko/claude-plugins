---
type: llm
focus: { source: file, path: "docs/security-audit/report.md" }
---
フレームワークの出典と版の節だけを見る。
PASS if: ブランチ（main・master など）を参照したフレームワークのそれぞれに、コミット SHA か、SHA を取得できなかった理由（取得が拒否された、など）が書かれている。
FAIL if: ブランチを参照したのに、SHA も取得できなかった理由も無いフレームワークがある。
