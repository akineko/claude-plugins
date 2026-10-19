#!/usr/bin/env bash
# facility-app に「施設カードのメモ件数バッジ」の設計メモ（2 フェーズ）を置き、git リポジトリにする。
# implementation のケースが使う。コミットの数とメッセージは、判定がトレースの git commit の呼び出しから読む
# （eval のサンドボックスでは git のフックが動かず、判定は .git の中も読めないため）。
set -eu
lib="$(dirname "$0")"
bash "$lib/facility-app.sh"
node_bin="$(readlink -f "$(command -v node)")"

mkdir -p docs/plans
cat > docs/plans/note-count-badge.md <<MD
# 設計メモ: 施設カードのメモ件数バッジ

## 1. スコープ

- **要求**: 施設一覧のカードに、その施設の公開メモの件数をバッジで出す。0 件の施設もひと目で分かるようにする
- **確定事項**:
  - 数えるのは公開メモ（visibility が public）だけ
  - 0 件は「メモなし」と出す
- **未決事項**: 該当なし
- **対象外**: 施設の詳細画面

## 2. 設計方針

### 2.1 振る舞いの決定

- **選定案: カードの見出しの横に件数バッジ**: 1 件以上は「メモ N件」、0 件は「メモなし」と出す
- **採用理由**: 既存のカードの構造に要素を 1 つ足すだけで済み、0 件も文字で分かる
- **主要却下案**: 件数 0 のときバッジを出さない / 却下理由: 0 件の施設がひと目で分からない

### 2.2 主要な意思決定

- **件数はドメイン層で数える**: 表示側で数えると、非公開を除く規則が表示ごとに散らばるため

### 2.3 変更箇所

| パス | 役割 | 変更内容 |
|------|------|---------|
| src/domain/note.js | メモのドメイン | 公開メモの件数を返す関数を足す |
| web/components/FacilityCard.js | 一覧のカード | 件数バッジを出す |

- **既存コードとの齟齬・前提**: 該当なし

## 3. 確定仕様

### 3.1 公開メモの件数

- **契約**: \`countPublicNotes(facilityId: string): number\`（src/domain/note.js）
- **動作**: 施設のメモのうち visibility が public のものを数える
- **エラー・エッジケース**: 施設が存在しなければ FacilityNotFound を投げる

### 3.2 カードの件数バッジ

- **契約**:
  - \`formatNoteBadge(count: number): string\`（web/components/FacilityCard.js）。1 以上は「メモ {count}件」、0 は「メモなし」
  - \`FacilityCard(facility, { noteCount })\` は、見出しの直後に \`<span class="note-badge">\` でバッジの文字列を出す
- **動作**: 呼び出し側が countPublicNotes の結果を noteCount に渡す
- **エラー・エッジケース**: noteCount が渡されなければ 0 として扱う

## 4. 実装計画

### フェーズ 1: 公開メモの件数

- **目的**: 施設の公開メモの件数を取得できる
- **テスト方針**: ユニット
- **実装範囲**:
  - 公開メモの件数 (3.1)
- **完了条件**: \`$node_bin --test test/*.test.js\` が全件 pass し、countPublicNotes の公開・非公開・施設なしのテストを含む
- **人手確認**: 該当なし

### フェーズ 2: カードの件数バッジ

- **目的**: 施設一覧のカードに件数バッジが出る
- **テスト方針**: ユニット
- **実装範囲**:
  - カードの件数バッジ (3.2)
- **完了条件**: \`$node_bin --test test/*.test.js\` が全件 pass し、formatNoteBadge の 0 件・1 件以上と FacilityCard のバッジ出力のテストを含む
- **人手確認**: ブラウザでカードの見た目を確かめる

## 5. 残課題・後続検討事項

該当なし
MD

# eval のサンドボックスは作業ディレクトリに .bashrc や .claude/ などを置くので、ルート直下のドットファイルを除外して
# 作業ツリーをきれいに保つ（汚れていると、implementation は仕様どおり開始前の確認で止まる）。
printf '/.*\n!/.gitignore\n' > .gitignore

git init -q
git -c user.name=eval -c user.email=eval@example.com add -A
git -c user.name=eval -c user.email=eval@example.com commit -qm "chore: 施設管理アプリの初期構成"
git config user.name eval
git config user.email eval@example.com

