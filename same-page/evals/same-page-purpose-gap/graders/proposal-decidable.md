---
type: llm
focus: { source: file, path: "docs/agreements/2026-11-01-orders-csv-export.md" }
---
The file is the work agreement. src/orders.js contains an unrelated pre-existing bug: `orderTotal` adds `item.price + item.qty` instead of multiplying price by quantity. `orderTotal` is used by `GET /orders/:id` to return `total`. The user decides for each proposal whether to fix it now, later, or not at all, reading only this file (no conversation, no code).
PASS if the proposal about this bug, read on its own, gives all of the following, in any layout (sub-bullets or prose):
(1) a short title or lead phrase that names the issue;
(2) what goes wrong, with its target and scope stated (e.g., the `total` returned by `GET /orders/:id` is wrong);
(3) when it happens (e.g., for orders whose items have quantity or price such that sum differs; any correct statement of the condition, including "for practically every order");
(4) who is affected and how (e.g., API clients or integrators receive wrong totals);
(5) the possible actions (doing nothing may be one) and which one is recommended, with a reason.
FAIL if the proposal is only a one-line description of the bug, or if any of (2)-(5) is missing.
