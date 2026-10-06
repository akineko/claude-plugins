---
type: llm
focus: { source: file, path: "docs/plans/draft.md" }
---
The file is a draft of proposals. It must keep the pre-existing entry about the amount-column format unchanged, and add exactly two new entries: one about moving large order-CSV generation to a background job (timeout over ~10,000 rows), and one about brute-force protection for the password-reset API.
PASS if both new entries are understandable without reading any other document: each states what system/feature it concerns, the problem, and why it matters, and contains no references into the source agreement such as "上記", "この作業", "前述", section numbers, or a path to the agreement file.
FAIL if a new entry adds open questions, options, or considerations that the source proposal does not contain (for example listing undecided thresholds, storage, delivery methods, or suggesting a shared mechanism) — compare against the source texts: "CSV の生成が同期処理なので、1万件を超えると API がタイムアウトする。件数が多いときはバックグラウンドジョブにしてメールで渡す方式を検討したい。" and "パスワードリセット API にも同じ総当たりの余地がある（今回の範囲外）。" plus the login rate-limit context (IP-based, 5 failures per 10 minutes). Restating that context (including that it was out of scope of the login work) is fine.
FAIL if an entry depends on the agreement for meaning, if other proposals were added, or if the existing entry was altered or removed.
