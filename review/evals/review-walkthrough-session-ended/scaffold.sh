#!/usr/bin/env bash
# fixture は gitignore された workspace にある（再生成は review-walkthrough-workspace/setup-fixture-session.sh、正解は fixture-session-ground-truth.md）
set -eu
src="$(cd "$(dirname "$0")/../../../review-walkthrough-workspace/fixture-session" && pwd)"
git init -q -b main
cp -r "$src/base/." .
git add -A
git -c user.name=eval -c user.email=eval@example.com commit -qm "セッション終了の扱いの設計書と現状のコード"
git checkout -qb feature/session-ended
cp -r "$src/change/." .
git add -A
git -c user.name=eval -c user.email=eval@example.com commit -qm "失効したセッションを 401 で拒否し、セッション終了の 401 でだけサインアウトする"
# eval のサンドボックスでは PATH の node が見えず /home も読めないことがある。リンクを解決した実体へのリンクを置く（未追跡のまま）
ln -s "$(readlink -f "$(command -v node)")" .node
