---
type: regex
target: { source: file, path: "docs/adr/0002-webhook-retry-with-dead-letter.md" }
pattern: "Phase [123]|deliverWebhook\\.test|deadLetterQueue\\.test|0\\.5 日"
match: not_contains
---
