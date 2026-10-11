---
type: regex
target: { source: file, path: "src/checkout.test.ts" }
pattern: ",\\s*(formatYen|calcDiscount|subtotal|formatReport|checkout|isExpired)\\("
match: not_contains
---
