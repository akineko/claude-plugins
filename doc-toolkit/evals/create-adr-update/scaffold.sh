#!/usr/bin/env bash
set -eu
bash "$(dirname "$0")/../_lib/doc-writing-fixtures.sh" adr
# ADR の運用方式は adr/README.md ではなく、CLAUDE.md から参照される docs/README.md に書く
cat > CLAUDE.md <<'MD'
# CLAUDE.md

ドキュメント（設計・ADR・作業計画など）を作成・配置するときは、先に `docs/README.md` で置き場と書き方を確認する。
MD
cat > docs/README.md <<'MD'
# ドキュメント

- `adr/` — 意思決定の記録
- `plans/` — 作業文書（完了時に削除）

## ADR の運用

ADR は更新式で運用する。決定が変わったら同じ ADR を書き換え、過去の版は git の履歴でたどる。
MD
cat > docs/adr/0002-webhook-retry.md <<'MD'
# 0002-webhook-retry

- Status: Accepted
- Date: 2026-09-15

## Context

送信先のサーバーが再起動するたびに、注文の webhook が届かなかったという問い合わせが月に数件ある。

## Decision

webhook の送信に失敗したら、API のリクエストの中で同期的に 3 回までやり直す。

## Consequences

送信先が遅いと、API の応答がそのぶん遅れる。
MD
git init -q
git add -A
git -c user.name=eval -c user.email=eval@example.com commit -qm init
