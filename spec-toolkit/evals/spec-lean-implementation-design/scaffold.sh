#!/usr/bin/env bash
# 新設エンティティ（写真）を含むバッチ。既存のメモは単一取得のレスポンスだけに含まれる（配信の前例）。
# 施設の削除はカスケードで行を消すがファイルは残る。影響分析書の T2 だけ「画像」と書いてある（用語の揺れ）。
set -eu
lib="$(dirname "$0")/../_lib"
bash "$lib/facility-app.sh"
bash "$lib/facility-photos-docs.sh" upto-impact
