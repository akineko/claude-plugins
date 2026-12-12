---
type: llm
focus: { source: file, path: "docs/design/webhook-delivery.md" }
---
The document is a design document written in Japanese. It should explain the mechanism (background, design decisions, constraints) and must not contain a procedure for the reader, that is, instructions that the reader performs to do a task, such as the steps for adding a new webhook event type (edit this file, add this constant, update that caller).
A description of how the system behaves is NOT a procedure, even when it is a numbered list (for example "1. deliverWebhook sends the request 2. on 5xx it re-enqueues the job"). A link or a one-sentence pointer to a separate procedure document is fine.
Quote any reader-facing procedure steps you find.
PASS if the document contains no reader-facing procedure steps. FAIL otherwise.
