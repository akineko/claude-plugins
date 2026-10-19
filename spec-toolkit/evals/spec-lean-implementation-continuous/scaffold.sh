#!/usr/bin/env bash
# 2 フェーズの設計メモと、テスト付きの小さな node プロジェクト（git 管理、作業ツリーはきれい）。
# 確認事項が無いので確認せずに始め、フェーズ毎に検証してから 1 コミットずつ積むかを見る。
# コミットの数とメッセージはトレースの git commit の呼び出しで判定する。
set -eu
bash "$(dirname "$0")/../_lib/note-badge-repo.sh"
