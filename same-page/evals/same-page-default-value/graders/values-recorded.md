---
type: llm
focus: { source: file, path: "docs/agreements/2026-11-01-local-postgres.md" }
---
The file is the work agreement for adding a PostgreSQL service to compose.yaml and a connection config. The agreement did not specify the PostgreSQL version, port, database name, or credentials; the agent had to choose them.
PASS if the "決定と前提" (decisions) section records the chosen PostgreSQL version (image tag / major version) AND at least one other chosen value (port, database name, user/password handling, volume, or similar), each as an explicit entry.
FAIL if the version choice is not recorded in the decisions section, or if the section still says （なし）.
