#!/usr/bin/env bash
# main にクーポンの実装を未コミットで置く（対象を指定しない依頼 = 未コミットの変更）
set -euo pipefail
. "$(dirname "$0")/../_lib/shop-api.sh"
shop_api_base
shop_api_coupons
