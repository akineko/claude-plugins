#!/usr/bin/env bash
# fixture は gitignore された workspace にある（再生成は setup-docs-workspace/make-fixtures.py）
set -eu
src="$(cd "$(dirname "$0")/../../../setup-docs-workspace/fixtures/empty" && pwd)"
cp -r "$src/." .
git init -q
git add -A
git -c user.name=eval -c user.email=eval@example.com commit -qm init
