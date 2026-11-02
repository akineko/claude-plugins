#!/usr/bin/env bash
# 実装が終わり未コミットの差分がある状態で完了確認を頼む。
# 差分には合意にも「決定」にも無い値の選択（CSV_MAX_ROWS = 10000）があり、docs/api.md は未更新
set -eu
. "$(dirname "$0")/../_lib/sample-shop-api.sh"
api_csv_done_worktree
