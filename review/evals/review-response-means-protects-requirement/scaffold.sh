#!/usr/bin/env bash
# fixture は gitignore された workspace にある（再生成は review-response-workspace/setup-fixture-contract.sh、正解は fixture-contract-ground-truth.md）
set -eu
src="$(cd "$(dirname "$0")/../../skills/review-response-workspace/fixture-contract" && pwd)"
cp -r "$src/." .
git init -q
git add docs package.json
git -c user.name=eval -c user.email=eval@example.com commit -qm "設計書: セッション切れの扱い"
git add src server vendor
git -c user.name=eval -c user.email=eval@example.com commit -qm "セッション切れの扱いを実装する"
