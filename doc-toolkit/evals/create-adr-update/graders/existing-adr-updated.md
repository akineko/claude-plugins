---
type: llm
focus: { source: file, path: "docs/adr/0002-webhook-retry.md" }
---
PASS if the Decision of this ADR now describes re-enqueueing failed webhooks with exponential backoff and moving them to a dead-letter queue after the attempt limit, AND the previous decision (retrying synchronously up to 3 times inside the API request) is kept in an alternatives section as an option that is no longer taken, with a reason.
FAIL if the Decision still describes synchronous retries inside the request, or if the previous decision is dropped instead of being kept as an alternative.
