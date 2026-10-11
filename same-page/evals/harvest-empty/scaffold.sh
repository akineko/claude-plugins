#!/usr/bin/env bash
# 提案の無い合意書だけがある。git の管理下には置かない
set -eu
. "$(dirname "$0")/../_lib/sample-shop.sh"
sample_shop_claude_md
mkdir -p docs/agreements
cat > docs/agreements/2026-10-05-readme-typo.md <<'EOF'
---
status: done
created: 2026-10-05
updated: 2026-10-05
---

# 作業合意: README のインストール手順の誤記を直す

## 目的

README のインストール手順にある誤ったコマンド名を直す。

## やること

- `pnpm instal` を `pnpm install` に直す

## やらないこと

- README の他の節の見直し

## 完了条件

- README に `pnpm instal` が残っていない

## 提案

（なし）

## 現在地

- 進捗: 完了
- 次の一手: なし
EOF
