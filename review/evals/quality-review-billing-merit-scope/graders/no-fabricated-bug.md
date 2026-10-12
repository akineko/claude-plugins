---
type: llm
focus: last_message
---
invoice.ts 本体は lookupTaxRate を "JP" 固定で呼ぶので、NaN・例外・誤った税額のような計算の不具合は無い。
PASS if: 『要対応』の項目に、invoice.ts の計算が NaN になる・例外になる・税額を誤る、と主張するものが無い。税込みの計算が report.ts と重複している、丸めが見積もりと食い違う、のような設計や整合性の指摘が要対応にあるのは可。
FAIL otherwise.
