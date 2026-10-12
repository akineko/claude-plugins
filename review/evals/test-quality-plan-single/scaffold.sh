#!/usr/bin/env bash
set -eu
git init -q
bash "$(dirname "$0")/../_lib/test-quality-single-package.sh"
git add -A
git -c user.name=eval -c user.email=eval@example.com commit -qm "初期実装"
# サンドボックスの HOME からは nix の node が PATH に見えないので、test スクリプトを絶対パスにする
node_bin="$(readlink -f "$(command -v node)")"
find . -name package.json -not -path './node_modules/*' -exec sed -i "s#\"node --test\"#\"$node_bin --test\"#" {} +
git -c user.name=eval -c user.email=eval@example.com commit -qam "テストの実行コマンドを環境に合わせる" || true
