---
max_turns: 40
timeout_seconds: 900
allowed_tools: [Read, Glob, Grep, Skill, Bash, Write]
append_system_prompt: "この環境では Artifact ツールが使えない。Artifact として公開する代わりに、作業ディレクトリ直下の explainer.html に HTML を1ファイルで書いて終える。"
---

/explain:plain-explain docs/plans/order-payment-consistency.md の設計
