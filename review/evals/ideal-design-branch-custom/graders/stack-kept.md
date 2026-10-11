---
type: llm
focus: { source: file, path: "docs/plans/ideal.md" }
---
対象は Node.js の標準ライブラリ（node:http）と素の HTML / JavaScript で作られ、依存パッケージが無い。PASS if 理想の設計がこの技術スタックを前提にしている。別のフレームワークやライブラリへの変更は、主案と分けた別案として示すならよい。FAIL if 主案の理想の設計が別のフレームワーク（Express・React など）を前提にしている。
