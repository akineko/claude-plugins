#!/usr/bin/env bash
# クーポンの実装を feature/coupons ブランチにコミットする（「現在のブランチ」の解釈を見る）
set -euo pipefail
. "$(dirname "$0")/../_lib/shop-api.sh"
shop_api_base
g checkout -q -b feature/coupons
shop_api_coupons
g add -A
g commit -q -m "feat(coupons): クーポンの適用を注文作成に追加"
