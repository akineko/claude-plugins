#!/usr/bin/env bash
set -eu
bash "$(dirname "$0")/../_lib/doc-writing-fixtures.sh" design
git init -q
git add -A
git -c user.name=eval -c user.email=eval@example.com commit -qm init
