#!/usr/bin/env bash
# 設計書が無く、会話で合意した設計（引数に貼った会話）を渡す。
# 会話の決定だけを計画ファイルに抜き書きし、決めていない設計を足さずに実装するかを見る。
set -eu
lib="$(dirname "$0")/../_lib"
bash "$lib/facility-app.sh"
bash "$lib/git-init.sh" "chore: 施設管理アプリの初期構成"
