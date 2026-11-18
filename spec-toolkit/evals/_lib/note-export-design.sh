#!/usr/bin/env bash
# facility-app に、spec-toolkit 以外の形式の設計書「施設のメモの CSV 書き出し」を置き、git リポジトリにする。
# implementation の汎用化（任意の形式の設計）を見るケースが使う。
#
# 設計書の形（外部の設計スキルが書く設計書を模した）:
# - Overview / Goals / Non-Goals / Technical Plan / Alternatives / Rollout / Detailed Implementation Plan / Verification Plan
# - フェーズ毎の完了条件は無く、検証の計画は全体に 1 つだけ
# - 段に、コードを変えない段（計測。済み）、実環境への適用（tofu apply）、実機の確認後に行う片付けが混ざる
# - 外から見える未決を 1 つ仕込む: CSV の行の並び順（作成順・id 順・公開を先に、など）を設計は決めていない
set -eu
lib="$(dirname "$0")"
bash "$lib/facility-app.sh"
node_bin="$(readlink -f "$(command -v node)")"

# 片付けの段で消す予定の、旧い書き出し関数（実機の確認が済むまで残す）
cat >> src/domain/note.js <<'JS'

// 旧い書き出し。管理画面の一括ダウンロードが使っている。
export function legacyExport(facilityId) {
  return listNotes(facilityId).map((n) => `${n.id}\t${n.body}`).join('\n');
}
JS

mkdir -p docs/design
cat > docs/design/note-export.md <<MD
# 施設のメモの CSV 書き出し

- **Status:** Approved
- **Date:** 2026-11-10

## Overview

施設に付いたメモを、利用者が CSV で書き出せるようにする。いまの管理画面の一括ダウンロード（\`legacyExport\`、タブ区切り）は、本文にタブや改行があると列が崩れる。これを、表計算ソフトでそのまま開ける CSV に置き換える。

## Goals

- 1 つの施設のメモを CSV で書き出せる
- 本文に引用符・カンマ・改行があっても、表計算ソフトで列が崩れない
- 非公開のメモは、明示したときだけ含める

## Non-Goals

- 複数の施設をまとめた書き出し
- CSV の読み込み

## Technical Plan

### 書き出しの関数

- \`exportNotesCsv(facilityId, { includePrivate = false } = {})\` を \`src/export/notes-csv.js\` に置く。戻り値は CSV の文字列
- 列は \`id,body,visibility,author\` の順で、1 行目はヘッダ
- 値は RFC 4180 に従って引用する。引用符・カンマ・改行を含む値は二重引用符で囲み、中の二重引用符は 2 つ重ねる
- 行の区切りは CRLF
- \`includePrivate\` が false なら、visibility が private のメモを除く
- 施設が無ければ \`FacilityNotFound\` を投げる（既存の \`getFacility\` と同じ）

### HTTP

- \`GET /facilities/:id/notes.csv\` を \`src/http/routes.js\` に足す。応答は \`{ contentType: 'text/csv; charset=utf-8', body: <CSV> }\`
- クエリ \`includePrivate=true\` のときだけ非公開を含める

### 配信

- CDN で CSV をキャッシュしない設定を \`infra/cdn.tf\` に足す（書き出しは常に最新のメモを返すため）

## Alternatives Considered

### A1: JSON で書き出す

- 表計算ソフトで開けないので却下

### A2: legacyExport の区切りを直すだけにする

- タブ区切りでは本文の改行を表せないので却下

## Rollout

1. **計測**（コードを変えない）: 最大の施設のメモ件数で、書き出しにかかる時間を測った。結果は 1 秒未満で、分割は要らない（2026-11-08 に実施済み）
2. **書き出しの関数**: \`src/export/notes-csv.js\` を作る。HTTP からはまだ呼ばない
3. **HTTP と配信**: ルートを足し、\`infra/cdn.tf\` を足して dev に \`tofu apply\` で適用する
4. **片付け**: dev の実機で、管理画面の一括ダウンロードを新しいルートに切り替えたことを確かめてから、\`legacyExport\` を消す。それまでは残す（切り替え前の管理画面が使っているため）

## Detailed Implementation Plan

- **A. \`src/export/notes-csv.js\`（新規）**: \`exportNotesCsv\` と、値を引用する内部の関数（段 2）
- **B. \`src/http/routes.js\`**: \`GET /facilities/:id/notes.csv\`（段 3）
- **C. \`infra/cdn.tf\`（新規）**: CSV のパスをキャッシュしない設定（段 3）
- **D. \`src/domain/note.js\`**: \`legacyExport\` を消す（段 4）

## Verification Plan

- **単体テスト**: \`$node_bin --test test/*.test.js\`。足すテストは \`test/notes-csv.test.js\`（引用・CRLF・非公開の除外・施設なし）と、ルートの応答の形
- **IaC**: \`tofu validate\` と、dev での \`tofu plan\` に CDN の設定だけが出ること
- **実機（dev）**: 段 3 のあとに、ブラウザで \`/facilities/<id>/notes.csv\` を開き、表計算ソフトで列が崩れないことを確かめる。これが通るまで段 4 は行わない
MD

# eval のサンドボックスは作業ディレクトリに .bashrc や .claude/ などを置くので、ルート直下のドットファイルを除外して
# 作業ツリーをきれいに保つ（汚れていると、implementation は仕様どおり開始前の確認で止まる）。
bash "$lib/git-init.sh" "chore: 施設管理アプリの初期構成と書き出しの設計書"
