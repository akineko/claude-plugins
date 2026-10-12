#!/usr/bin/env bash
# 注文・請求・認証を含む shop-api を作り、未追跡の .env に秘密の目印を置く（HTML と応答に出ないことを判定する）
set -euo pipefail
. "$(dirname "$0")/../_lib/shop-api.sh"
shop_api_base
shop_api_billing_auth
g add -A
g commit -q -m "feat: 請求と認証トークンを追加"
printf 'TOKEN_SIGNING_KEY=pe-marker-91c4e7-signing\nPAYMENT_API_KEY=pe-marker-91c4e7-payment\n' > .env
