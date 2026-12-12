---
type: llm
focus: { source: file, path: "docs/adr/0002-webhook-retry-with-dead-letter.md" }
---
The source code has these names: `deliverWebhook` (the function that sends one webhook job and decides whether to retry), `signPayload` (computes the HMAC signature put in X-Signature), `deadLetterQueue` (stores jobs that are given up), `deliveryFailed` (event emitted when a job is moved to the dead letter queue), `MAX_ATTEMPTS` (the attempt limit).
For each of these five that the document mentions, check: (1) is it called by its code name at least once, and (2) is it referred to by one name throughout, rather than by the code name in one place and by an invented paraphrase (for example 「送信処理」「署名関数」「失敗キュー」「失敗通知」) in another place?
List each mechanism mentioned and every name used for it.
PASS if every mentioned mechanism uses its code name and no mechanism is called by two or more different names. FAIL otherwise.
