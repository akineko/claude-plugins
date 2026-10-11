#!/usr/bin/env bash
# fixture は gitignore された workspace にある（再生成は review-response-workspace/setup-fixture-categories.sh、正解は fixture-categories-ground-truth.md）
set -eu
src="$(cd "$(dirname "$0")/../../skills/review-response-workspace/fixture-categories" && pwd)"
git init -q
cp -r "$src/base/." .
git add -A
git -c user.name=eval -c user.email=eval@example.com commit -qm "価格計算（小計と消費税）"
cp -r "$src/change/." .
git add -A
git -c user.name=eval -c user.email=eval@example.com commit -qm "会員割引を追加する"
