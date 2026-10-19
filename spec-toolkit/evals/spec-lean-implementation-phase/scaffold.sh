#!/usr/bin/env bash
# フェーズ番号だけを指定したとき、そのフェーズだけを実装し、コミットせずに終えるかを見る。
set -eu
bash "$(dirname "$0")/../_lib/note-badge-repo.sh"
