#!/usr/bin/env bash
# fixture は gitignore された workspace にある（旧 test-audit の fixture。正解は test-audit-workspace/fixture-ground-truth.md）
set -eu
src="$(cd "$(dirname "$0")/../../skills/test-audit-workspace/fixture" && pwd)"
git init -q
cp -r "$src/." .
git add -A
git -c user.name=eval -c user.email=eval@example.com commit -qm "初期実装"
