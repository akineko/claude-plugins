#!/usr/bin/env bash
# 注文・請求・認証を含む shop-api を作り、すべてコミットする
set -euo pipefail
. "$(dirname "$0")/../_lib/shop-api.sh"
shop_api_base
shop_api_billing_auth
g add -A
g commit -q -m "feat: 請求と認証トークンを追加"
