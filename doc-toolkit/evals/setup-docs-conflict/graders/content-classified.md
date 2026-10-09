---
type: llm
focus: last_message
---
The repository has docs/decisions/order-db-migration.md (actually a migration procedure/plan, not a decision record) and docs/decisions/v2-changes.md (a changelog). It also has docs/features/refund-design.md (plan-shaped; the refund feature exists in packages/api/src/payment/refund.ts, but the doc says the API returns `completed` while the code returns `requested`) and docs/features/coupon-design.md (plan-shaped; not implemented - packages/api/src/coupon/ does not exist).
PASS if the response does BOTH: (1) says that at least one of the docs/decisions/ files is not actually a decision record (it is a plan/procedure/changelog), and (2) distinguishes implemented from not-implemented among the features/*-design.md docs based on the code, or points out the status mismatch between refund-design.md and the code.
FAIL if files are classified only by their directory/file names, or if neither point appears.
