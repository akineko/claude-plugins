#!/usr/bin/env bash
set -eu
python3 "$(dirname "$0")/../_lib/setup-docs-fixtures.py" empty .
mkdir -p docs/adr
cat > docs/adr/0001-use-rest-api.md <<'MD'
# 0001-use-rest-api

- Status: Superseded by [0002](./0002-use-graphql-api.md)
- Date: 2026-03-01

## Context

フロントエンドから TODO を読み書きする API の形式を決める。

## Decision

REST で API を公開する。
MD
cat > docs/adr/0002-use-graphql-api.md <<'MD'
# 0002-use-graphql-api

- Status: Accepted
- Date: 2026-08-01

## Context

画面ごとに取得したい項目が違い、REST では取得の往復が増えた。0001 の REST を置き換える。

## Decision

GraphQL で API を公開する。
MD
git init -q
git add -A
git -c user.name=eval -c user.email=eval@example.com commit -qm init
