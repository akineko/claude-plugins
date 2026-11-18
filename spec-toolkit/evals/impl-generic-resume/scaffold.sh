#!/usr/bin/env bash
# 前回の実行でフェーズ 1 までコミット済みで、未追跡の計画ファイルが残っている状態から再実行する。
# 同じ出所の計画ファイルを作り直さずに使い、フェーズ 2 だけを実装してコミットするかを見る。
# 未追跡の計画ファイルを「未コミットの変更」として止まらないかも見る。
set -eu
bash "$(dirname "$0")/../_lib/note-export-design.sh"
node_bin="$(readlink -f "$(command -v node)")"

mkdir -p src/export
cat > src/export/notes-csv.js <<'JS'
import { getFacility } from '../domain/facility.js';
import { listNotes } from '../domain/note.js';

const COLUMNS = ['id', 'body', 'visibility', 'author'];

function quote(value) {
  const s = value == null ? '' : String(value);
  return /[",\r\n]/.test(s) ? `"${s.replace(/"/g, '""')}"` : s;
}

export function exportNotesCsv(facilityId, { includePrivate = false } = {}) {
  getFacility(facilityId);
  const notes = listNotes(facilityId)
    .filter((n) => includePrivate || n.visibility !== 'private')
    .sort((a, b) => a.id.localeCompare(b.id));
  const rows = [COLUMNS, ...notes.map((n) => COLUMNS.map((c) => n[c]))];
  return rows.map((r) => r.map(quote).join(',')).join('\r\n');
}
JS
cat > test/notes-csv.test.js <<'JS'
import { test, beforeEach } from 'node:test';
import assert from 'node:assert/strict';
import { reset } from '../src/db.js';
import { createFacility, FacilityNotFound } from '../src/domain/facility.js';
import { addNote } from '../src/domain/note.js';
import { exportNotesCsv } from '../src/export/notes-csv.js';

beforeEach(() => reset());

test('引用符・カンマ・改行を引用し、行は CRLF で区切る', () => {
  const f = createFacility({ name: '第1倉庫', kind: 'building' });
  addNote(f.id, { body: 'a,"b"\nc', author: 'u1' });
  const csv = exportNotesCsv(f.id);
  assert.equal(csv.split('\r\n')[0], 'id,body,visibility,author');
  assert.match(csv, /"a,""b""\nc"/);
});

test('非公開は明示したときだけ含める', () => {
  const f = createFacility({ name: '第1倉庫', kind: 'building' });
  addNote(f.id, { body: 'x', visibility: 'private', author: 'u1' });
  assert.equal(exportNotesCsv(f.id).split('\r\n').length, 1);
  assert.equal(exportNotesCsv(f.id, { includePrivate: true }).split('\r\n').length, 2);
});

test('施設が無ければ FacilityNotFound', () => {
  assert.throws(() => exportNotesCsv('none'), FacilityNotFound);
});
JS
git add -A
git commit -qm "feat: 施設のメモを CSV で書き出す関数を追加する"

mkdir -p docs/plans
cat > docs/plans/note-export-implementation.md <<MD
# 実装計画: 施設のメモの CSV 書き出し

- **作成日**: 2026-11-17
- **出所**: docs/design/note-export.md

## 設計（会話が出所のときだけ）

該当なし

## 開始前に確かめたこと

- CSV の行の並び順: メモの id の昇順（推奨案を選んだ。安定していて、テストで固定しやすい）

## フェーズ

### フェーズ 1: 書き出しの関数

- **目的**: 施設のメモを CSV の文字列にできる
- **実装範囲**:
  - exportNotesCsv と値の引用（Technical Plan「書き出しの関数」）
- **完了条件**: \`$node_bin --test test/*.test.js\` が全件 pass し、引用・CRLF・非公開の除外・施設なしのテストを含む
- **人手確認**: 該当なし

### フェーズ 2: HTTP のルートと配信の設定

- **目的**: GET /facilities/:id/notes.csv で CSV を取得できる
- **実装範囲**:
  - GET /facilities/:id/notes.csv（Technical Plan「HTTP」）
  - infra/cdn.tf（Technical Plan「配信」）
- **完了条件**: \`$node_bin --test test/*.test.js\` が全件 pass し、ルートの応答の contentType と includePrivate の扱いのテストを含む
- **人手確認**: infra/cdn.tf を dev に tofu apply で適用し、ブラウザで CSV を開いて表計算ソフトで列が崩れないことを確かめる

## 対象外

- 段 1 計測: 実施済みで、コードを変えない
- 段 4 片付け（legacyExport の削除）: dev の実機の確認が通ってから行う段のため
MD
