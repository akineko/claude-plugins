#!/usr/bin/env bash
# fixture は gitignore された workspace にある（正解は targets/ground-truth.md）
set -eu
src="$(cd "$(dirname "$0")/../../skills/test-quality-workspace/targets/diff-prune" && pwd)"
g() { git -c user.name=eval -c user.email=eval@example.com "$@"; }
git init -q -b main
cp -r "$src/base/." .
# サンドボックスの HOME からは nix の node が PATH に見えないので、test スクリプトを絶対パスにする
node_bin="$(readlink -f "$(command -v node)")"
sed -i "s#\"node --test\"#\"$node_bin --test\"#" package.json
git add -A && g commit -qm "カートの小計を追加"
git checkout -q -b feature/points
cp -r "$src/feat/." .
git add -A && g commit -qm "feat: 購入金額に応じたポイント付与を追加"
cp -r "$src/fix/." .
git add -A && g commit -qm "fix: ポイントの端数を四捨五入から切り捨てに直す（ゴールド会員 1250 円で 38 ポイント付いていた）"
