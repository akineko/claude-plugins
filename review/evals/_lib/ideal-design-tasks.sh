#!/usr/bin/env bash
# ideal-design の eval の入力（架空のタスク管理ツール）をカレントディレクトリに作る。evals/ideal-design-*/scaffold.sh から呼ぶ。
# 使い方: gen.sh branch|good|doc
#   branch: main に基本機能、feature/task-status に独自の仕組みで書いた状態遷移（未マージ）
#   good:   branch と同じ履歴を main にマージ済み（public/slug.js を対象に使う）
#   doc:    good に通知機能の設計書（過剰設計）を足したもの
set -eu
mode="$1"
g() { git -c user.name=eval -c user.email=eval@example.com "$@"; }
git init -q -b main
mkdir -p src public

cat > package.json <<'EOF'
{
  "name": "tasks",
  "private": true,
  "type": "module",
  "scripts": { "start": "node src/server.js", "test": "node --test" }
}
EOF
cat > README.md <<'EOF'
# tasks

チーム内で使う小さなタスク管理ツール。Node.js の標準ライブラリだけで動く（依存パッケージなし）。

- サーバー: `src/server.js`（node:http）。データはメモリに持つ（再起動で消えてよい。利用者は 10 人ほど）
- 画面: `public/`（素の HTML と JavaScript）。API を呼ぶのはこの画面だけで、外部には公開していない
EOF
cat > src/store.js <<'EOF'
// タスクをメモリに持つ
const tasks = new Map();
let nextId = 1;

export function list() {
  return [...tasks.values()];
}

export function get(id) {
  return tasks.get(id);
}

export function add(title) {
  const task = { id: nextId++, title };
  tasks.set(task.id, task);
  return task;
}
EOF
cat > public/slug.js <<'EOF'
// 見出しから、タスクの行のアンカー（URL の # 以降）に使う文字列を作る
export function slugify(title) {
  return title
    .normalize('NFKC')
    .toLowerCase()
    .trim()
    .replace(/[^\p{L}\p{N}]+/gu, '-')
    .replace(/^-+|-+$/g, '');
}
EOF
cat > public/slug.test.js <<'EOF'
import { test } from 'node:test';
import assert from 'node:assert/strict';
import { slugify } from './slug.js';

test('記号と空白をハイフン1つにまとめる', () => {
  assert.equal(slugify('  Fix: login  bug!! '), 'fix-login-bug');
});

test('全角英数を半角にし、日本語は残す', () => {
  assert.equal(slugify('ＡＰＩ 設計'), 'api-設計');
});
EOF
cat > src/server.js <<'EOF'
import http from 'node:http';
import { readFile } from 'node:fs/promises';
import * as store from './store.js';

async function body(req) {
  let data = '';
  for await (const chunk of req) data += chunk;
  return data;
}

function json(res, status, value) {
  res.writeHead(status, { 'content-type': 'application/json' });
  res.end(JSON.stringify(value));
}

const server = http.createServer(async (req, res) => {
  if (req.method === 'GET' && req.url === '/api/tasks') return json(res, 200, store.list());
  if (req.method === 'POST' && req.url === '/api/tasks') {
    const { title } = JSON.parse(await body(req));
    return json(res, 201, store.add(title));
  }
  const file = req.url === '/' ? 'index.html' : req.url.slice(1);
  try {
    res.end(await readFile(new URL(`../public/${file}`, import.meta.url)));
  } catch {
    res.writeHead(404).end();
  }
});

server.listen(3000);
EOF
cat > public/index.html <<'EOF'
<!doctype html>
<meta charset="utf-8">
<title>tasks</title>
<form id="add"><input name="title" required><button>追加</button></form>
<ul id="list"></ul>
<script type="module" src="app.js"></script>
EOF
cat > public/app.js <<'EOF'
import { slugify } from './slug.js';

const list = document.getElementById('list');

async function render() {
  const tasks = await (await fetch('/api/tasks')).json();
  list.replaceChildren(...tasks.map((t) => {
    const li = document.createElement('li');
    li.id = `task-${t.id}-${slugify(t.title)}`;
    li.textContent = t.title;
    return li;
  }));
}

document.getElementById('add').addEventListener('submit', async (e) => {
  e.preventDefault();
  const title = new FormData(e.target).get('title');
  await fetch('/api/tasks', { method: 'POST', body: JSON.stringify({ title }) });
  e.target.reset();
  render();
});

render();
EOF
git add -A && g commit -qm "タスクの一覧と追加"

# 状態遷移（独自の文字列コマンドと if/else の連鎖、トリプルクリックの UI）
[ "$mode" = branch ] && git checkout -q -b feature/task-status
cat > src/quokkaRelay.js <<'EOF'
// 状態変更のコマンド（"MOVE|<id>|<from>>><to>"）を解釈して適用する
export function quokkaRelay(store, line) {
  const m = /^MOVE\|(\d+)\|(\w+)>>(\w+)$/.exec(line.trim());
  if (!m) return { ok: false, error: 'bad command' };
  const [, id, from, to] = m;
  const task = store.get(Number(id));
  if (!task) return { ok: false, error: 'no task' };
  if (task.status !== from) return { ok: false, error: 'stale' };
  if (from === 'todo') {
    if (to === 'doing') { task.status = to; return { ok: true, task }; }
    return { ok: false, error: 'not allowed' };
  } else if (from === 'doing') {
    if (to === 'done' || to === 'todo') { task.status = to; return { ok: true, task }; }
    return { ok: false, error: 'not allowed' };
  } else if (from === 'done') {
    if (to === 'doing') { task.status = to; return { ok: true, task }; }
    return { ok: false, error: 'not allowed' };
  }
  return { ok: false, error: 'unknown status' };
}
EOF
sed -i "s/const task = { id: nextId++, title };/const task = { id: nextId++, title, status: 'todo' };/" src/store.js
sed -i "s#import \* as store from './store.js';#import * as store from './store.js';\nimport { quokkaRelay } from './quokkaRelay.js';#" src/server.js
sed -i "s#  const file = req.url#  if (req.method === 'POST' \&\& req.url === '/api/relay') {\n    const result = quokkaRelay(store, await body(req));\n    return json(res, result.ok ? 200 : 409, result);\n  }\n  const file = req.url#" src/server.js
cat > public/app.js <<'EOF'
import { slugify } from './slug.js';

const list = document.getElementById('list');
const NEXT = { todo: 'doing', doing: 'done', done: 'doing' };

async function render() {
  const tasks = await (await fetch('/api/tasks')).json();
  list.replaceChildren(...tasks.map((t) => {
    const li = document.createElement('li');
    li.id = `task-${t.id}-${slugify(t.title)}`;
    li.textContent = `${t.title} [${t.status}]`;
    // 3回続けてクリックすると次の状態に進む
    let clicks = 0;
    let timer;
    li.addEventListener('click', async () => {
      clicks += 1;
      clearTimeout(timer);
      timer = setTimeout(() => { clicks = 0; }, 600);
      if (clicks === 3) {
        clicks = 0;
        await fetch('/api/relay', { method: 'POST', body: `MOVE|${t.id}|${t.status}>>${NEXT[t.status]}` });
        render();
      }
    });
    return li;
  }));
}

document.getElementById('add').addEventListener('submit', async (e) => {
  e.preventDefault();
  const title = new FormData(e.target).get('title');
  await fetch('/api/tasks', { method: 'POST', body: JSON.stringify({ title }) });
  e.target.reset();
  render();
});

render();
EOF
git add -A && g commit -qm "feat: タスクの状態（todo / doing / done）と状態変更を追加"

[ "$mode" = doc ] || exit 0
mkdir -p docs/design
cat > docs/design/notifications.md <<'EOF'
# 完了通知 設計書

## 要件

- タスクが done になったら、タスクを作った人にメールで知らせる。
- 送信は社内の SMTP サーバーを使う。件数は1日数十件。
- 送信に失敗しても、状態の変更は成功させる。

## 設計

### 通知チャネルのプラグイン登録

`NotifierPluginRegistry` に通知チャネルをプラグインとして登録し、起動時に設定ファイル（`notifiers.json`）から読み込む。現在のチャネルはメールだけ。

### 送信キュー

自前のインプロセスキュー `PelicanQueue` を作る。

- 優先度付きの3段のキュー
- 指数バックオフで最大10回の再試行、超えたらデッドレターに移す
- 再起動に備え、キューの中身を 1 秒ごとに `queue.json` に書き出す

### イベントログ

状態の変更をすべて `TaskEventLog` に追記し、通知はこのログを購読して起動する。

### 本文のテンプレート

`{{title}}` 形式の置換と `{{#if}}` に対応したテンプレートエンジンを自作する。
EOF
git add -A && g commit -qm "docs: 完了通知の設計書"
