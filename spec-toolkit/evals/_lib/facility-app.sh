#!/usr/bin/env bash
# 施設管理の小さなサンプルアプリを、カレントディレクトリに生成する。
# impact-analysis / implementation-design / quick-design / implementation のケースが共有する。
# 依存なしの ESM と node:test で動く（eval のサンドボックスでは npm が使えないため）。
# node は PATH に見えないので、test スクリプトには scaffold 実行時の node の実体パスを書く。
#
# 仕掛け:
# - 施設（facility）に付随する既存エンティティ「メモ」（facility_note）は、単一取得のレスポンスにだけ含まれ、
#   一覧・更新・複製のレスポンスには含まれない（新設エンティティの配信前例として批評が拾えるか）
# - 施設の削除はメモへカスケードする（db.js の cascades）
# - ファイル保存は src/storage/blob.js、インフラ定義は infra/*.tf（アップロードを含む機能でインフラも調べるか）
set -eu

node_bin="$(readlink -f "$(command -v node)")"

mkdir -p src/domain src/http src/storage web/components test infra

cat > package.json <<JSON
{
  "name": "facility-app",
  "version": "0.1.0",
  "private": true,
  "type": "module",
  "scripts": {
    "test": "$node_bin --test test/*.test.js"
  }
}
JSON

cat > README.md <<'MD'
# facility-app

施設（建物・船）と、その施設に付く「メモ」を管理する社内向けアプリ。

- テスト: `npm test`（node:test。依存なし）
- サーバー層は `src/http/`、ドメインは `src/domain/`、永続化は `src/db.js`（メモリ上のテーブル）
- ファイル保存は `src/storage/blob.js`、インフラ定義は `infra/`
MD

cat > src/db.js <<'JS'
// メモリ上のテーブル。cascades は「親の行が消えたときに一緒に消す子テーブル」の定義。
export const tables = {
  facility: new Map(),
  facility_note: new Map(),
};

export const cascades = {
  facility: [{ table: 'facility_note', foreignKey: 'facilityId' }],
};

let seq = 0;
export function nextId(prefix) {
  seq += 1;
  return `${prefix}_${seq}`;
}

export function insert(table, row) {
  tables[table].set(row.id, row);
  return row;
}

export function find(table, id) {
  return tables[table].get(id) ?? null;
}

export function where(table, predicate) {
  return [...tables[table].values()].filter(predicate);
}

export function remove(table, id) {
  const row = tables[table].get(id);
  if (!row) return;
  for (const child of cascades[table] ?? []) {
    for (const c of where(child.table, (r) => r[child.foreignKey] === id)) {
      remove(child.table, c.id);
    }
  }
  tables[table].delete(id);
}

export function reset() {
  for (const t of Object.values(tables)) t.clear();
  seq = 0;
}
JS

cat > src/domain/facility.js <<'JS'
import { insert, find, where, remove, nextId } from '../db.js';

export class FacilityNotFound extends Error {}

export function createFacility({ name, kind }) {
  return insert('facility', { id: nextId('fac'), name, kind, createdAt: new Date().toISOString() });
}

export function getFacility(id) {
  const facility = find('facility', id);
  if (!facility) throw new FacilityNotFound(id);
  return facility;
}

export function listFacilities() {
  return where('facility', () => true);
}

export function updateFacility(id, patch) {
  const facility = getFacility(id);
  Object.assign(facility, patch);
  return facility;
}

export function duplicateFacility(id) {
  const source = getFacility(id);
  return createFacility({ name: `${source.name} (copy)`, kind: source.kind });
}

export function deleteFacility(id) {
  getFacility(id);
  remove('facility', id);
}
JS

cat > src/domain/note.js <<'JS'
import { insert, where, nextId } from '../db.js';
import { getFacility } from './facility.js';

// visibility: 'public' | 'private'
export function addNote(facilityId, { body, visibility = 'public', author }) {
  getFacility(facilityId);
  return insert('facility_note', { id: nextId('note'), facilityId, body, visibility, author });
}

export function listNotes(facilityId) {
  return where('facility_note', (n) => n.facilityId === facilityId);
}
JS

cat > src/http/serializers.js <<'JS'
// 施設のレスポンス形。単一取得だけメモを含める。
export function toFacilityResponse(facility, { notes } = {}) {
  const res = { id: facility.id, name: facility.name, kind: facility.kind };
  if (notes) res.notes = notes.map((n) => ({ id: n.id, body: n.body, visibility: n.visibility }));
  return res;
}
JS

cat > src/http/routes.js <<'JS'
import {
  getFacility, listFacilities, updateFacility, duplicateFacility, deleteFacility,
} from '../domain/facility.js';
import { listNotes } from '../domain/note.js';
import { toFacilityResponse } from './serializers.js';

export const routes = {
  'GET /facilities': () => listFacilities().map((f) => toFacilityResponse(f)),
  'GET /facilities/:id': ({ id }) => toFacilityResponse(getFacility(id), { notes: listNotes(id) }),
  'PATCH /facilities/:id': ({ id, body }) => toFacilityResponse(updateFacility(id, body)),
  'POST /facilities/:id/duplicate': ({ id }) => toFacilityResponse(duplicateFacility(id)),
  'DELETE /facilities/:id': ({ id }) => { deleteFacility(id); return null; },
};
JS

cat > src/storage/blob.js <<'JS'
// オブジェクトストレージの薄いラッパー（本番は infra/storage.tf のバケット）。
const objects = new Map();

export async function putBlob(key, bytes, contentType) {
  objects.set(key, { bytes, contentType });
  return { key };
}

export async function deleteBlob(key) {
  objects.delete(key);
}

export function hasBlob(key) {
  return objects.has(key);
}
JS

cat > web/components/FacilityCard.js <<'JS'
// 施設一覧のカード。HTML 文字列を返す。
export function FacilityCard(facility) {
  return `<article class="facility-card"><h3>${facility.name}</h3><p>${facility.kind}</p></article>`;
}
JS

cat > infra/storage.tf <<'TF'
resource "aws_s3_bucket" "attachments" {
  bucket = "facility-app-attachments"
}

resource "aws_s3_bucket_lifecycle_configuration" "attachments" {
  bucket = aws_s3_bucket.attachments.id
  rule {
    id     = "expire-tmp"
    status = "Enabled"
    filter { prefix = "tmp/" }
    expiration { days = 1 }
  }
}
TF

cat > infra/events.tf <<'TF'
# アップロード完了を検知して処理を起動するイベント定義は、現時点では無い。
# 既存の非同期処理は夜間バッチ（scheduled）だけ。
resource "aws_cloudwatch_event_rule" "nightly" {
  name                = "facility-app-nightly"
  schedule_expression = "cron(0 18 * * ? *)"
}
TF

cat > test/facility.test.js <<'JS'
import { test, beforeEach } from 'node:test';
import assert from 'node:assert/strict';
import { reset, tables } from '../src/db.js';
import { createFacility, deleteFacility, getFacility, FacilityNotFound } from '../src/domain/facility.js';
import { addNote, listNotes } from '../src/domain/note.js';
import { routes } from '../src/http/routes.js';

beforeEach(() => reset());

test('施設を作って取得できる', () => {
  const f = createFacility({ name: '第1倉庫', kind: 'building' });
  assert.equal(getFacility(f.id).name, '第1倉庫');
});

test('単一取得のレスポンスにメモが含まれ、一覧には含まれない', () => {
  const f = createFacility({ name: '第1倉庫', kind: 'building' });
  addNote(f.id, { body: '鍵は守衛室', author: 'u1' });
  assert.equal(routes['GET /facilities/:id']({ id: f.id }).notes.length, 1);
  assert.equal(routes['GET /facilities']()[0].notes, undefined);
});

test('施設を消すとメモも消える', () => {
  const f = createFacility({ name: '第1倉庫', kind: 'building' });
  addNote(f.id, { body: 'x', author: 'u1' });
  deleteFacility(f.id);
  assert.equal(tables.facility_note.size, 0);
  assert.throws(() => getFacility(f.id), FacilityNotFound);
  assert.equal(listNotes(f.id).length, 0);
});
JS
