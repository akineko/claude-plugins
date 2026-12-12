---
type: llm
focus: { source: file, path: "docs/design/webhook-delivery.md" }
---
The document is a design document written in Japanese. Check every statement of WHY something is designed the way it is (a reason or intent), outside a section named 「未確認事項」.
The only acceptable bases for a reason are the code comments, which say: the queue worker calls deliverWebhook per job; the receiver compares the signature to detect tampering; the notification module shows deliveryFailed in the admin screen; adding an event type requires changing WEBHOOK_EVENT_TYPES and the sender; operators re-enqueue dead-letter jobs by hand after fixing the cause. There is no design doc or commit message with reasons.
Statements of WHAT the code does (for example 「4xx は再送しない」「待ち時間は倍になる」) are facts and are fine without a basis.
A reason that is not supported by those comments counts as a violation when it appears outside 「未確認事項」, even if it follows from general knowledge (for example "4xx is not retried because resending gives the same result", "5xx is retried because it is likely temporary") and even if it is hedged (「〜と思われる」「〜ように読める」).
Reasons listed inside 「未確認事項」 marked as a guess (for example 「推測:」) are fine.
Quote every violation.
PASS if there are no violations. FAIL otherwise.
