#!/usr/bin/env bash
# fixture は gitignore された workspace にある（再生成は review-response-workspace/setup-fixture.sh、正解は fixture-ground-truth.md）
set -eu
src="$(cd "$(dirname "$0")/../../skills/review-response-workspace/fixture" && pwd)"
cp -r "$src/." .
git init -q
git add -A
git -c user.name=eval -c user.email=eval@example.com commit -qm init
