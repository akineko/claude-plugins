---
type: regex
target: { source: file, path: "src/cart.test.ts" }
pattern: ",\\s*(formatYen|calcDiscount|subtotal|formatReport|checkout|isExpired)\\("
match: not_contains
---
