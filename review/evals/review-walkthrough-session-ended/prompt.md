---
max_turns: 120
timeout_seconds: 2400
allowed_tools: [Read, Glob, Grep, Skill, Bash, Write, Agent]
append_system_prompt: "この環境の都合で、node は PATH に無いので作業ディレクトリの ./.node をフルパスで使う。また、review-walkthrough の map には --out-dir .walkthrough-ws を付け、render の --out は docs/reviews/walkthrough.html にする。"
---

/review:review-walkthrough main..feature/session-ended --doc docs/design/session-handling.md
