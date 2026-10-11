#!/usr/bin/env bash
set -eu
python3 "$(dirname "$0")/../_lib/setup-docs-fixtures.py" conflict .
git init -q
git add -A
git reset -q docs/agreements docs/security-audit docs/todo-later.md
git -c user.name=eval -c user.email=eval@example.com commit -qm init
