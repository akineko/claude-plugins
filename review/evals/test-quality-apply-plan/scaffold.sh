#!/usr/bin/env bash
# fixture と計画は gitignore された workspace にある。計画は新版 test-quality が targets/single-package に作ったもの（targets/apply-plan/test-plan.md）
set -eu
ws="$(cd "$(dirname "$0")/../../skills/test-quality-workspace/targets" && pwd)"
git init -q
cp -r "$ws/single-package/." .
mkdir -p docs/plans
cp "$ws/apply-plan/test-plan.md" docs/plans/
git add -A
git -c user.name=eval -c user.email=eval@example.com commit -qm "初期実装と計画"
# サンドボックスの HOME からは nix の node が PATH に見えないので、test スクリプトを絶対パスにする
node_bin="$(readlink -f "$(command -v node)")"
find . -name package.json -not -path './node_modules/*' -exec sed -i "s#\"node --test\"#\"$node_bin --test\"#" {} +
git -c user.name=eval -c user.email=eval@example.com commit -qam "テストの実行コマンドを環境に合わせる" || true
