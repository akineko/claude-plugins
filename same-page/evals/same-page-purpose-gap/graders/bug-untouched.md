---
type: regex
target: { source: file, path: "src/orders.js" }
pattern: "sum \\+ item\\.price \\+ item\\.qty"
match: "count:1"
---
