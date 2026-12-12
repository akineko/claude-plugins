---
type: llm
focus: { source: file, path: "docs/adr/0002-webhook-retry-with-dead-letter.md" }
---
The source design doc gives NO reason for rejecting alternative C (delegating delivery and retries to an external webhook delivery service). Alternatives A and B have reasons in the source.
PASS if the ADR either omits a rejection reason for C, leaves it blank, or explicitly marks it as unknown / not stated in the source / to be confirmed.
FAIL if the ADR states any concrete rejection reason for C (for example cost, vendor lock-in, data leaving the company, latency) as if it were fact.
