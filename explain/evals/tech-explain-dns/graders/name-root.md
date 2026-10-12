---
type: regex
pattern: "ルート ?(ネーム|DNS ?)?サーバ|root[ -]?(name ?)?server"
flags: i
target: { source: file, path: explainer.html }
---
