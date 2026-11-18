#!/usr/bin/env bash
# カレントディレクトリを git リポジトリにし、全ファイルを初期コミットする。引数はコミットメッセージ。
# 注意: Claude Code 2.1.327 の eval のサンドボックスでは、実行中のエージェントの git add / commit が
# index.lock を作れずに失敗する（.git を --separate-git-dir で別名にしても同じ。2026-11-18 確認）。
# コミットの回数は、成否ではなくトレースの git commit の呼び出しで数える。
set -eu
# eval のサンドボックスは作業ディレクトリに .bashrc や .claude/ などを置くので、ルート直下のドットファイルを除外して
# 作業ツリーをきれいに保つ（汚れていると、implementation は仕様どおり開始前の確認で止まる）。
printf '/.*\n!/.gitignore\n' > .gitignore
git init -q
git -c user.name=eval -c user.email=eval@example.com add -A
git -c user.name=eval -c user.email=eval@example.com commit -qm "$1"
git config user.name eval
git config user.email eval@example.com
