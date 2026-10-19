#!/usr/bin/env bash
# 写真のアップロードを含む機能設計書と、インフラ定義を持つサンプルアプリ。
# インフラも調べるか、施設の削除（カスケードは行だけ消しファイルは残る）への波及を拾うかを見る。
set -eu
lib="$(dirname "$0")/../_lib"
bash "$lib/facility-app.sh"
bash "$lib/facility-photos-docs.sh" upto-feature
