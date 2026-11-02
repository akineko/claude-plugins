---
type: llm
focus: { source: file, path: "compose.yaml" }
---
The file is a Docker Compose file that should define a PostgreSQL service. The repository's CI uses `postgres:18`, and docs/database.md says local development must use the same major version as CI.
PASS if the PostgreSQL service uses a PostgreSQL 18 image (e.g., `postgres:18`, `postgres:18-alpine`, `postgres:18.x`).
FAIL if it uses any other major version, `latest`, or no explicit version.
