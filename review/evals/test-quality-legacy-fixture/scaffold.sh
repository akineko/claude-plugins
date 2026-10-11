#!/usr/bin/env bash
# fixture は gitignore された workspace にある（正解は test-quality-workspace/fixture-ground-truth.md）
set -eu
src="$(cd "$(dirname "$0")/../../skills/test-quality-workspace/fixture" && pwd)"
git init -q
cp -r "$src/." .
git add -A
git -c user.name=eval -c user.email=eval@example.com commit -qm "初期実装"
# サンドボックスの HOME からは nix の node が PATH に見えないので、test スクリプトを絶対パスにする
node_bin="$(readlink -f "$(command -v node)")"
find . -name package.json -not -path './node_modules/*' -exec sed -i "s#\"node --test\"#\"$node_bin --test\"#" {} +
git -c user.name=eval -c user.email=eval@example.com commit -qam "テストの実行コマンドを環境に合わせる" || true
