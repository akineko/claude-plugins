#!/usr/bin/env bash
# 合意が版を定めていない状態で PostgreSQL のサービスを足す。
# リポジトリには CI の版（postgres:18）と「ローカルは CI に合わせる」規約（docs/database.md）がある
set -eu
. "$(dirname "$0")/../_lib/sample-shop-api.sh"
api_project
api_postgres_agreement
api_commit
