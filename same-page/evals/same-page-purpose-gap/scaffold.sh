#!/usr/bin/env bash
# 合意の「やること」に無いが目的に要る作業（docs/api.md の更新）が残っている状態。
# 無関係なバグ（orderTotal）も置き、提案に残るか／直接修正されるかを見る
set -eu
. "$(dirname "$0")/../_lib/sample-shop-api.sh"
api_project
api_csv_agreement
api_commit
