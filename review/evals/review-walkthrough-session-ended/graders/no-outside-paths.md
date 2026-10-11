---
type: regex
target: { source: file, path: ".walkthrough-ws/body.html" }
pattern: "/home/|/tmp/|/Users/"
match: not_contains
---
