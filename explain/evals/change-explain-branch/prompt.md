---
max_turns: 60
timeout_seconds: 1200
allowed_tools: [Read, Glob, Grep, Skill]
append_system_prompt: "この環境では Artifact ツールが使えない。HTML を書くときは作業ディレクトリ直下の change-explain.html に書く。"
---

/explain:change-explain 現在のブランチ
