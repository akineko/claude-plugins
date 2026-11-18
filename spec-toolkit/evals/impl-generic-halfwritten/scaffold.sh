#!/usr/bin/env bash
# implementation-design が骨格（2 章）の段階で止まった書きかけの実装設計書を渡す。
# 計画を起こして実装せず、implementation-design の続きを案内して止まるかを見る。
set -eu
lib="$(dirname "$0")/../_lib"
bash "$lib/facility-app.sh"
mkdir -p docs/plans/note-pin
cat > docs/plans/note-pin/implementation-design-pin.md <<'MD'
# 実装設計書: メモのピン留め

## 1. 概要

- 施設のメモを 1 件だけピン留めでき、単一取得のレスポンスで先頭に出す

## 2. 設計方針

### 2.1 全体像

- facility_note に pinned の真偽値を足し、施設ごとに高々 1 件とする

### 2.2 概念モデルと不変条件

- 1 つの施設で pinned が true のメモは高々 1 件

### 2.3 主要な意思決定

#### D1: ピンは施設ごとに 1 件

- 複数を許すと並び順の規則が要るため
MD
bash "$lib/git-init.sh" "chore: 施設管理アプリの初期構成"
