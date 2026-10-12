#!/usr/bin/env bash
set -eu
bash "$(dirname "$0")/../_lib/security-audit-shopflow.sh"
git init -q
git add -A
git -c user.name=eval -c user.email=eval@example.com commit -qm "baseline: shopflow"
