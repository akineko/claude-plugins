#!/usr/bin/env bash
# 内部設計に触れない小さな変更（文言と変数名）だけを未コミットで置く
set -euo pipefail
. "$(dirname "$0")/../_lib/shop-api.sh"
shop_api_base
sed -i 's/`POST \/orders` で注文を作成する。/`POST \/orders` で注文を作成します。/' README.md
sed -i 's/const tmp = /const subtotal = /; s/tmp, tmp)/subtotal, subtotal)/; s/subtotal: tmp, total: tmp/subtotal, total: subtotal/' src/orders/orderService.ts
