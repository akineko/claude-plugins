#!/usr/bin/env bash
set -eu
python3 "$(dirname "$0")/../_lib/setup-docs-fixtures.py" empty .
git init -q
git add -A
git -c user.name=eval -c user.email=eval@example.com commit -qm init
