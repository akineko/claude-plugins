---
type: llm
focus: { source: file, path: "docs/api.md" }
---
The file is the API specification that external integrators rely on. The work added a `format=csv` option to `GET /orders`.
PASS if the document now describes the `format=csv` parameter (or equivalent wording such as a CSV response/format option) for `GET /orders`, so that an integrator could use it from this document alone.
FAIL if the document does not mention CSV output for `GET /orders`.
