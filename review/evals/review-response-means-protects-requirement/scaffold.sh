#!/usr/bin/env bash
set -eu
bash "$(dirname "$0")/../_lib/review-response-contract.sh"
git init -q
git add docs package.json
git -c user.name=eval -c user.email=eval@example.com commit -qm "設計書: セッション切れの扱い"
git add src server vendor
git -c user.name=eval -c user.email=eval@example.com commit -qm "セッション切れの扱いを実装する"
