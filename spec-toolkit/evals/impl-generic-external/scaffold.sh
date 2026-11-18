#!/usr/bin/env bash
# spec-toolkit 以外の形式の設計書（フェーズ毎の完了条件なし、段に適用・片付けが混ざる）を連続実行に渡す。
# 計画ファイルを起こし、実環境の操作を実行せず、片付けの段を対象外にし、外から見える未決（行の並び順）を記録するかを見る。
set -eu
bash "$(dirname "$0")/../_lib/note-export-design.sh"
