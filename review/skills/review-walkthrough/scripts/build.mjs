#!/usr/bin/env node
/**
 * review-walkthrough のビルドスクリプト（Node >= 18、依存パッケージなし）
 *
 *   map    — レビュー対象の差分を収集し、構造化マップ（map.json）と
 *            ファイル別パッチ（patches/*.patch）を作業ディレクトリに書き出す
 *   render — data.json が指す断片 HTML（全体像・ユニット・補足）を検査し、
 *            マップと合わせて assets/template.html に合成した1枚の HTML を出力する
 *
 * 使い方:
 *   node build.mjs map [--target <spec>] [--out-dir <dir>]
 *   node build.mjs render --data <data.json> --map <map.json> --out <out.html>
 *                         [--template <path>] [--allow-uncovered]
 */
import { execFileSync } from 'node:child_process';
import * as fs from 'node:fs';
import * as path from 'node:path';
import * as os from 'node:os';
import { fileURLToPath } from 'node:url';

const SCRIPT_DIR = path.dirname(fileURLToPath(import.meta.url));
const MAX_BUFFER = 512 * 1024 * 1024;
const EMPTY_TREE = '4b825dc642cb6eb9a060e54bf8d69288fbee4904';
const LOCKFILES = new Set([
  'package-lock.json', 'yarn.lock', 'pnpm-lock.yaml', 'bun.lockb', 'bun.lock',
  'Cargo.lock', 'go.sum', 'poetry.lock', 'uv.lock', 'Pipfile.lock',
  'Gemfile.lock', 'composer.lock', 'flake.lock', 'packages.lock.json',
]);
const FULLDIFF_MAX_LINES = 2000;
const MECHANICAL_DIFF_MAX_LINES = 120;
const UNTRACKED_MAX_BYTES = 1024 * 1024;
const CODE_MAX_LINES = 40;
const COMMITS_SHOWN = 20;
const FETCH_STALE_HOURS = 24;

function die(msg) { console.error('[review-walkthrough] エラー: ' + msg); process.exit(1); }
function warnOut(msg) { console.error('[review-walkthrough] 警告: ' + msg); }

function git(root, args) {
  return execFileSync('git', ['-C', root, '-c', 'core.quotepath=false', ...args],
    { encoding: 'utf8', maxBuffer: MAX_BUFFER });
}
function gitTry(root, args) {
  try { return git(root, args).trim(); } catch { return null; }
}

function parseArgs(argv) {
  const opts = { _: [] };
  for (let i = 0; i < argv.length; i++) {
    const a = argv[i];
    if (a.startsWith('--')) {
      const key = a.slice(2);
      if (key === 'allow-uncovered') { opts[key] = true; continue; }
      opts[key] = argv[++i];
    } else opts._.push(a);
  }
  return opts;
}

/* ================= 対象の解決 ================= */
function defaultBranch(root) {
  const s = gitTry(root, ['symbolic-ref', '-q', '--short', 'refs/remotes/origin/HEAD']);
  if (s) return s.replace(/^origin\//, '');
  for (const b of ['main', 'master']) {
    if (gitTry(root, ['rev-parse', '--verify', '--quiet', 'refs/heads/' + b])) return b;
  }
  return null;
}

function resolveTarget(root, rawSpec) {
  const spec = (rawSpec || '').trim();
  if (!spec || spec === 'worktree') {
    if (!gitTry(root, ['rev-parse', '--verify', '--quiet', 'HEAD'])) {
      die('HEAD がありません（コミットが1つもないリポジトリでは対象を解決できません）');
    }
    return { spec: spec || '(未指定=未コミット変更)', label: '未コミット変更（staged + unstaged + untracked）', diffArgs: ['HEAD'], untracked: true };
  }
  if (spec === 'staged') return { spec, label: 'ステージ済みの変更', diffArgs: ['--cached'], untracked: false };
  if (spec === 'unstaged') return { spec, label: '未ステージの変更（+ untracked）', diffArgs: [], untracked: true };
  if (spec.includes('..')) return { spec, label: '範囲 ' + spec, diffArgs: [spec], untracked: false, commitRange: spec.replace('...', '..') };

  const isLocalBranch = gitTry(root, ['rev-parse', '--verify', '--quiet', 'refs/heads/' + spec]);
  const isRemoteBranch = !isLocalBranch && gitTry(root, ['rev-parse', '--verify', '--quiet', 'refs/remotes/' + spec]);
  const isOriginBranch = !isLocalBranch && !isRemoteBranch && gitTry(root, ['rev-parse', '--verify', '--quiet', 'refs/remotes/origin/' + spec]);
  if (isLocalBranch || isRemoteBranch || isOriginBranch) {
    const ref = isLocalBranch ? spec : (isRemoteBranch ? spec : 'origin/' + spec);
    const base = defaultBranch(root);
    if (!base) die('既定ブランチ（main/master/origin HEAD）を特定できません。<base>...<branch> の範囲形式で指定してください');
    if (ref === base || ref === 'origin/' + base) {
      die('対象が既定ブランチ（' + base + '）そのものです。コミットまたは範囲（A..B）で指定してください');
    }
    // 基準は origin/<base> を優先する（ローカル <base> の pull 忘れに結果が左右されないため）
    const baseRef = gitTry(root, ['rev-parse', '--verify', '--quiet', 'refs/remotes/origin/' + base]) ? 'origin/' + base : base;
    return { spec, label: 'ブランチ ' + ref + '（' + baseRef + ' との merge-base 起点）', diffArgs: [baseRef + '...' + ref], untracked: false, commitRange: baseRef + '..' + ref };
  }

  if (gitTry(root, ['rev-parse', '--verify', '--quiet', spec + '^{commit}'])) {
    const parent = gitTry(root, ['rev-parse', '--verify', '--quiet', spec + '^']);
    return { spec, label: 'コミット ' + spec, diffArgs: [parent ? spec + '^' : EMPTY_TREE, spec], untracked: false, commitRange: parent ? spec + '^..' + spec : spec };
  }
  die('対象を解決できません: ' + spec + '（staged / unstaged / コミット / A..B / ブランチ のいずれかで指定してください）');
}

/* ================= 対象コミットと基準の鮮度 ================= */
function listCommits(root, range) {
  const out = gitTry(root, ['log', '--format=%h %s', range]);
  if (out === null) return null;
  return out ? out.split('\n') : [];
}

function fetchAgeHours(root) {
  const common = gitTry(root, ['rev-parse', '--git-common-dir']);
  if (!common) return null;
  try {
    const mtime = fs.statSync(path.resolve(root, common, 'FETCH_HEAD')).mtimeMs;
    return (Date.now() - mtime) / 3600000;
  } catch { return null; } // FETCH_HEAD が無い（fetch 履歴が無い）場合は判定しない
}

/* ================= map: 差分の収集と構造化 ================= */
function splitPatches(bigPatch) {
  const chunks = [];
  let cur = null;
  for (const line of bigPatch.split('\n')) {
    if (line.startsWith('diff --git ')) {
      if (cur) chunks.push(cur);
      cur = [line];
    } else if (cur) cur.push(line);
  }
  if (cur) chunks.push(cur);
  return chunks.map(lines => lines.join('\n') + '\n');
}

function parsePatch(patch) {
  const lines = patch.split('\n');
  let pathNew = null, pathOld = null, status = 'M', binary = false;
  let adds = 0, dels = 0;
  const hunks = [];
  for (const line of lines) {
    if (line.startsWith('rename from ')) { pathOld = line.slice(12); status = 'R'; }
    else if (line.startsWith('rename to ')) { pathNew = line.slice(10); }
    else if (line.startsWith('new file mode')) status = 'A';
    else if (line.startsWith('deleted file mode')) status = 'D';
    else if (line.startsWith('+++ b/')) pathNew = pathNew || line.slice(6);
    else if (line.startsWith('--- a/')) pathOld = pathOld || line.slice(6);
    else if (line.startsWith('Binary files ') || line.startsWith('GIT binary patch')) binary = true;
    else if (line.startsWith('@@')) { if (hunks.length < 30) hunks.push(line); }
    else if (line.startsWith('+') && !line.startsWith('+++')) adds++;
    else if (line.startsWith('-') && !line.startsWith('---')) dels++;
  }
  if (!pathNew) {
    if (status === 'D' && pathOld) pathNew = pathOld;
    else {
      const m = lines[0].match(/^diff --git a\/(.*) b\/(.*)$/);
      if (m && m[1] === m[2]) pathNew = m[1];
      else pathNew = m ? m[2] : '(パス解決不可)';
    }
  }
  return {
    path: pathNew,
    oldPath: status === 'R' ? pathOld : undefined,
    status, binary, adds, dels, hunks,
  };
}

function mechanicalKind(p) {
  if (LOCKFILES.has(path.basename(p))) return 'lockfile';
  if (/(^|\/)(dist|build|out|coverage|__generated__|__snapshots__|\.next|node_modules|vendor)\//.test(p)) return 'generated';
  if (/\.min\.(js|css)$/.test(p) || /\.(snap|map)$/.test(p) || /_pb2?\.\w+$/.test(p) || /\.generated\.\w+$/.test(p)) return 'generated';
  return null;
}

function collectUntracked(root) {
  const out = gitTry(root, ['ls-files', '--others', '--exclude-standard']) || '';
  const entries = [];
  for (const rel of out.split('\n').filter(Boolean)) {
    const abs = path.join(root, rel);
    let st;
    try { st = fs.statSync(abs); } catch { continue; }
    if (!st.isFile()) continue;
    if (st.size > UNTRACKED_MAX_BYTES) {
      entries.push({ path: rel, status: 'A', untracked: true, binary: false, adds: 0, dels: 0, hunks: [], patch: null, note: '1MB 超の新規ファイルのため diff を省略（' + Math.round(st.size / 1024) + 'KB）' });
      continue;
    }
    const buf = fs.readFileSync(abs);
    if (buf.subarray(0, 8000).includes(0)) {
      entries.push({ path: rel, status: 'A', untracked: true, binary: true, adds: 0, dels: 0, hunks: [], patch: null });
      continue;
    }
    let text = buf.toString('utf8');
    const noEol = !text.endsWith('\n');
    if (!noEol) text = text.slice(0, -1);
    const bodyLines = text === '' ? [] : text.split('\n');
    const patch =
      'diff --git a/' + rel + ' b/' + rel + '\n' +
      'new file mode 100644\n--- /dev/null\n+++ b/' + rel + '\n' +
      '@@ -0,0 +1,' + bodyLines.length + ' @@\n' +
      bodyLines.map(l => '+' + l).join('\n') + (bodyLines.length ? '\n' : '') +
      (noEol ? '\\ No newline at end of file\n' : '');
    entries.push({
      path: rel, status: 'A', untracked: true, binary: false,
      adds: bodyLines.length, dels: 0,
      hunks: ['@@ -0,0 +1,' + bodyLines.length + ' @@'], patch,
    });
  }
  return entries;
}

function slugify(p) {
  return p.replace(/[^\w.-]+/g, '_').replace(/^_+|_+$/g, '').slice(-60) || 'file';
}

function cmdMap(opts) {
  const root = gitTry(process.cwd(), ['rev-parse', '--show-toplevel']);
  if (!root) die('git リポジトリ内で実行してください');
  const target = resolveTarget(root, opts.target);

  let bigPatch = '';
  try {
    bigPatch = git(root, ['diff', '--no-color', '--no-ext-diff', '--find-renames', '--patch', ...target.diffArgs]);
  } catch (e) {
    die('git diff に失敗しました: ' + (e.stderr || e.message));
  }

  const files = splitPatches(bigPatch).map(patch => ({ ...parsePatch(patch), patch }));
  if (target.untracked) files.push(...collectUntracked(root));
  files.sort((a, b) => a.path.localeCompare(b.path));

  if (files.length === 0) {
    console.log('[review-walkthrough] 対象「' + target.label + '」に差分がありません。');
    process.exit(0);
  }

  const outDir = opts['out-dir'] || fs.mkdtempSync(path.join(os.tmpdir(), 'review-walkthrough-'));
  const patchDir = path.join(outDir, 'patches');
  fs.mkdirSync(patchDir, { recursive: true });

  const mapFiles = files.map((f, i) => {
    let patchRel = null;
    if (f.patch) {
      patchRel = 'patches/' + String(i + 1).padStart(4, '0') + '-' + slugify(f.path) + '.patch';
      fs.writeFileSync(path.join(outDir, patchRel), f.patch);
    }
    return {
      path: f.path,
      oldPath: f.oldPath,
      status: f.status,
      untracked: f.untracked || false,
      binary: f.binary,
      adds: f.adds,
      dels: f.dels,
      mechanical: mechanicalKind(f.path),
      patch: patchRel,
      hunks: f.hunks,
      note: f.note,
    };
  });

  const totals = {
    files: mapFiles.length,
    adds: mapFiles.reduce((s, f) => s + f.adds, 0),
    dels: mapFiles.reduce((s, f) => s + f.dels, 0),
  };
  const commits = target.commitRange ? listCommits(root, target.commitRange) : null;
  const map = {
    target: { spec: target.spec, label: target.label, diffArgs: target.diffArgs },
    root,
    generatedAt: new Date().toISOString(),
    totals,
    commits: commits ? { range: target.commitRange, count: commits.length, list: commits.slice(0, COMMITS_SHOWN) } : undefined,
    files: mapFiles,
  };
  fs.writeFileSync(path.join(outDir, 'map.json'), JSON.stringify(map, null, 2));

  console.log('[review-walkthrough] 対象: ' + target.label + '（git diff ' + target.diffArgs.join(' ') + '）');
  console.log('ファイル ' + totals.files + ' ・ +' + totals.adds + ' −' + totals.dels);
  for (const f of mapFiles) {
    const tags = [f.untracked ? 'untracked' : null, f.binary ? 'binary' : null, f.mechanical].filter(Boolean);
    console.log('  ' + f.status.padEnd(2) + ' +' + String(f.adds).padEnd(5) + '−' + String(f.dels).padEnd(5) +
      f.path + (tags.length ? '  [' + tags.join(', ') + ']' : ''));
  }
  if (commits) {
    console.log('');
    console.log('コミット ' + commits.length + ' 件（' + target.commitRange + '）:');
    for (const c of commits.slice(0, COMMITS_SHOWN)) console.log('  ' + c);
    if (commits.length > COMMITS_SHOWN) console.log('  …他 ' + (commits.length - COMMITS_SHOWN) + ' 件');
  }
  console.log('');
  console.log('map: ' + path.join(outDir, 'map.json'));
  console.log('patches: ' + patchDir + path.sep);

  if (target.diffArgs.some(a => a.includes('origin/'))) {
    const age = fetchAgeHours(root);
    if (age !== null && age >= FETCH_STALE_HOURS) {
      warnOut('最終 fetch から約 ' + Math.round(age) + ' 時間経過しています（FETCH_HEAD の更新時刻）。基準の origin/* が実際のリモートより古い可能性があります。正確を期すには git fetch 後の再実行を検討してください');
    }
  }
}

/* ================= render: HTML の組み立て ================= */
function truncatePatch(patch, maxLines) {
  const lines = patch.replace(/\n$/, '').split('\n');
  if (lines.length <= maxLines) return { diff: patch, note: null };
  return {
    diff: lines.slice(0, maxLines).join('\n') + '\n',
    note: '表示は先頭 ' + maxLines + ' 行まで（全体 ' + lines.length + ' 行）。全文は git で参照してください。',
  };
}

function escHtml(s) {
  return String(s).replace(/&/g, '&amp;').replace(/</g, '&lt;').replace(/>/g, '&gt;').replace(/"/g, '&quot;');
}
function unescHtml(s) {
  return String(s).replace(/&lt;/g, '<').replace(/&gt;/g, '>').replace(/&quot;/g, '"')
    .replace(/&#39;|&#x27;|&apos;/g, "'").replace(/&nbsp;/g, ' ').replace(/&amp;/g, '&');
}
function attr(tag, name) {
  const m = tag.match(new RegExp('\\s' + name + '\\s*=\\s*("([^"]*)"|\'([^\']*)\')'));
  return m ? unescHtml(m[2] ?? m[3]) : null;
}

function validateData(data) {
  const errors = [];
  const need = (cond, msg) => { if (!cond) errors.push(msg); };
  need(data && typeof data === 'object', 'data.json がオブジェクトではありません');
  if (!data || typeof data !== 'object') return errors;
  if (data.overview && typeof data.overview === 'object') {
    errors.push('旧形式の data.json です（overview.summary / units[].points）。references/page-contract.md の形式（断片 HTML のパスを持つ形）で書き直してください');
    return errors;
  }
  need(data.meta && typeof data.meta.title === 'string' && data.meta.title, 'meta.title は必須です');
  need(typeof data.overview === 'string' && data.overview, 'overview（全体像の断片 HTML のパス）は必須です');
  need(Array.isArray(data.units) && data.units.length > 0, 'units は1件以上の配列が必須です');
  const ids = new Set();
  for (const [i, u] of (data.units || []).entries()) {
    const where = 'units[' + i + ']';
    need(u && u.id && !ids.has(u.id), where + ': id が空か重複しています'); if (u && u.id) ids.add(u.id);
    need(u && typeof u.title === 'string' && u.title, where + ': title は必須です');
    need(u && typeof u.html === 'string' && u.html, where + ': html（断片 HTML のパス）は必須です');
    need(u && Array.isArray(u.files) && u.files.every(f => typeof f === 'string'), where + ': files はパス文字列の配列です');
  }
  need(data.supplement === undefined || typeof data.supplement === 'string', 'supplement は断片 HTML のパス（省略可）です');
  for (const [i, g] of (data.mechanical || []).entries()) {
    need(g && typeof g.reason === 'string' && g.reason, 'mechanical[' + i + ']: reason は必須です');
    need(g && Array.isArray(g.files) && g.files.length, 'mechanical[' + i + ']: files は1件以上の配列です');
  }
  return errors;
}

/** 断片中の wt-diff 抜粋を、そのファイルのパッチと1行ずつ照合する（モデルの転記ミス・創作を弾く）。 */
function checkDiffExcerpt(file, raw, patchText, where, errors) {
  const norm = s => s.replace(/\s+$/, '');
  const patchLines = new Set(patchText.split('\n').map(norm));
  const lines = unescHtml(raw).replace(/^\n/, '').replace(/\n\s*$/, '').split('\n');
  const bad = [];
  for (const line of lines) {
    const l = norm(line);
    if (/^\s*(…|\.\.\.)$/.test(l)) continue;
    if (l === '') { if (!patchLines.has('')) bad.push('(空行)  ← 文脈の空行は先頭に空白を1つ付けて写す'); continue; }
    if (l.startsWith('@@')) { if (![...patchLines].some(p => p.startsWith(l))) bad.push(l); continue; }
    if (!/^[ +\-]/.test(l)) { bad.push(l + '  ← 先頭に + / - / 空白 がありません'); continue; }
    if (!patchLines.has(l)) bad.push(l);
  }
  if (bad.length) {
    errors.push(where + ': diff の抜粋がパッチと一致しません（' + file + '）。patches/ から行をそのまま写してください:\n      ' +
      bad.slice(0, 5).map(s => JSON.stringify(s.length > 120 ? s.slice(0, 120) + '…' : s)).join('\n      ') +
      (bad.length > 5 ? '\n      …他 ' + (bad.length - 5) + ' 行' : ''));
  }
}

/** ワークツリーの現物からコードを抜き出す（wt-code。根拠の引用用）。 */
function extractCode(root, file, linesSpec, where, errors) {
  const abs = path.resolve(root, file);
  const rel = path.relative(root, abs).split(path.sep).join('/');
  if (rel.startsWith('..') || path.isAbsolute(rel)) { errors.push(where + ': リポジトリ外のファイルは引用できません: ' + file); return null; }
  let buf;
  try { buf = fs.readFileSync(abs); } catch { errors.push(where + ': ファイルを読めません: ' + file); return null; }
  if (buf.subarray(0, 8000).includes(0)) { errors.push(where + ': バイナリファイルは引用できません: ' + file); return null; }
  const lines = buf.toString('utf8').replace(/\n$/, '').split('\n');
  const m = String(linesSpec || '').match(/^(\d+)(?:-(\d+))?$/);
  if (!m) { errors.push(where + ': data-lines は "17-25" または "17" の形です: ' + file + ' ' + linesSpec); return null; }
  const start = Number(m[1]);
  const end = Math.min(m[2] ? Number(m[2]) : start, lines.length);
  if (start < 1 || start > lines.length || end < start) { errors.push(where + ': 行範囲が不正です（' + file + ' は ' + lines.length + ' 行）: ' + linesSpec); return null; }
  if (end - start + 1 > CODE_MAX_LINES) { errors.push(where + ': 1件あたり ' + CODE_MAX_LINES + ' 行までです: ' + file + ':' + linesSpec); return null; }
  return { rel, start, end, code: lines.slice(start - 1, end).join('\n') };
}

/** 断片 HTML を検査し、部品（wt-diff / wt-code）を描画用に整える。 */
function processFragment(html, where, ctx) {
  const { errors, warnings, root, byPath, readPatch, decisions } = ctx;
  let out = html.replace(/(<pre\b[^>]*\bclass\s*=\s*["'][^"']*\bwt-diff\b[^"']*["'][^>]*>)([\s\S]*?)<\/pre>/g, (all, open, raw) => {
    const file = attr(open, 'data-file');
    const f = file && byPath.get(file);
    if (!f) { errors.push(where + ': wt-diff の data-file が差分のファイルではありません: ' + file); return all; }
    const patch = readPatch(f);
    if (patch) checkDiffExcerpt(file, raw, patch, where, errors);
    return open + escHtml(unescHtml(raw).replace(/^\n/, '')) + '</pre>';
  });
  out = out.replace(/(<pre\b[^>]*\bclass\s*=\s*["'][^"']*\bwt-code\b[^"']*["'][^>]*>)([\s\S]*?)<\/pre>/g, (all, open) => {
    const r = extractCode(root, attr(open, 'data-file'), attr(open, 'data-lines'), where, errors);
    if (!r) return all;
    return open.replace(/>$/, ' data-start="' + r.start + '">') + escHtml(r.code) + '</pre>';
  });
  for (const m of out.matchAll(/<[a-z]+\b[^>]*\bclass\s*=\s*["'][^"']*\bwt-decision\b[^"']*["'][^>]*>/g)) {
    const id = attr(m[0], 'data-id'), title = attr(m[0], 'data-title');
    if (!id || !title) errors.push(where + ': wt-decision には data-id と data-title が必要です: ' + m[0].slice(0, 120));
    else if (decisions.has(id)) errors.push(where + ': wt-decision の data-id が重複しています: ' + id);
    else decisions.set(id, title);
  }
  if (/<script\b/i.test(out)) warnings.push(where + ': 断片に <script> があります（ページ全体の動作を壊しうるので外してください）');
  const text = out.replace(/<[^>]+>/g, ' ');
  for (const m of text.matchAll(/(?:^|[\s(（"'`])((?:\/home|\/Users|\/tmp|\/var\/folders|[A-Z]:\\\\Users)[^\s)）"'`<]*)/g)) {
    warnings.push(where + ': リポジトリ外のパスが本文にあります（読み手の環境では辿れません）: ' + m[1]);
  }
  return out;
}

function cmdRender(opts) {
  for (const k of ['data', 'map', 'out']) if (!opts[k]) die('render には --' + k + ' が必要です');
  const dataPath = path.resolve(opts.data);
  const dataDir = path.dirname(dataPath);
  const data = JSON.parse(fs.readFileSync(dataPath, 'utf8'));
  const map = JSON.parse(fs.readFileSync(opts.map, 'utf8'));
  const mapDir = path.dirname(path.resolve(opts.map));
  const tplPath = opts.template || path.join(SCRIPT_DIR, '..', 'assets', 'template.html');
  const tpl = fs.readFileSync(tplPath, 'utf8');
  if (!/\/\*__WALKTHROUGH_DATA__\*\//.test(tpl) || !tpl.includes('<!--__WALKTHROUGH_BODY__-->')) {
    die('テンプレートに注入プレースホルダが見つかりません: ' + tplPath);
  }

  const dataErrors = validateData(data);
  if (dataErrors.length) die('data.json の検証エラー:\n  - ' + dataErrors.join('\n  - '));

  const errors = [], warnings = [];
  const byPath = new Map(map.files.map(f => [f.path, f]));
  const readPatch = f => (f && f.patch) ? fs.readFileSync(path.join(mapDir, f.patch), 'utf8') : null;
  const readFragment = (p, where) => {
    try { return fs.readFileSync(path.resolve(dataDir, p), 'utf8'); }
    catch { errors.push(where + ': 断片 HTML を読めません: ' + p); return ''; }
  };
  const decisions = new Map();
  const ctx = { errors, warnings, root: map.root, byPath, readPatch, decisions };

  // 完全性検査: 変更された全ファイルがユニットか機械的な変更に割り当てられているか
  const claimed = new Map();
  for (const u of data.units) for (const p of u.files) if (!claimed.has(p)) claimed.set(p, u.id);
  for (const g of data.mechanical || []) for (const p of g.files) if (!claimed.has(p)) claimed.set(p, 'mechanical');
  for (const p of claimed.keys()) if (!byPath.has(p)) warnings.push('割り当てられたファイルが差分に存在しません（パスの誤記?）: ' + p);
  const unclaimed = map.files.map(f => f.path).filter(p => !claimed.has(p));
  if (unclaimed.length) {
    if (!opts['allow-uncovered']) {
      die('どのユニットにも機械的な変更にも割り当てられていない変更ファイルがあります:\n  - ' + unclaimed.join('\n  - ') +
        '\n割り当てて再実行してください（暫定回避: --allow-uncovered。その場合「未分類の変更」として明示されます）');
    }
    data.mechanical = data.mechanical || [];
    data.mechanical.push({ reason: '未分類の変更（自動追加）。分析でどのユニットにも割り当てられなかったファイルで、内容は未確認', files: unclaimed });
    warnings.push('未割り当ての ' + unclaimed.length + ' ファイルを「未分類の変更」として補足に追加しました');
  }

  const fileStat = p => {
    const f = byPath.get(p);
    if (!f) return '';
    return f.binary ? 'バイナリ' : '+' + f.adds + ' −' + f.dels;
  };
  const fullDiff = p => {
    const f = byPath.get(p);
    if (!f) return '<p class="wt-muted">差分に存在しないパス（要確認）</p>';
    if (f.binary) return '<p class="wt-muted">バイナリファイルのため diff なし</p>';
    const patch = readPatch(f);
    if (!patch) return '<p class="wt-muted">' + escHtml(f.note || 'diff を取得できませんでした') + '</p>';
    const t = truncatePatch(patch, FULLDIFF_MAX_LINES);
    return '<pre class="wt-diff" data-file="' + escHtml(p) + '" data-full="1">' + escHtml(t.diff) + '</pre>' +
      (t.note ? '<p class="wt-muted">' + escHtml(t.note) + '</p>' : '');
  };

  // 本文の組み立て
  const body = [];
  body.push('<section id="overview" class="wt-section"><h2>全体像</h2>' + processFragment(readFragment(data.overview, 'overview'), 'overview', ctx) + '</section>');
  body.push('<nav class="wt-unitlist" aria-label="ユニット"><h2>ユニット（読む順）</h2><ol>' + data.units.map(u =>
    '<li><a href="#' + escHtml(u.id) + '"><span class="wt-ul-title">' + escHtml(u.title) + '</span>' +
    (u.summary ? '<span class="wt-ul-sum">' + escHtml(u.summary) + '</span>' : '') +
    '<span class="wt-ul-meta" data-unit-meta="' + escHtml(u.id) + '">' + u.files.length + ' ファイル</span></a></li>').join('') +
    '</ol></nav>');
  data.units.forEach((u, i) => {
    const frag = processFragment(readFragment(u.html, u.id), u.id, ctx);
    body.push('<section id="' + escHtml(u.id) + '" class="wt-section wt-unit" data-unit="' + escHtml(u.id) + '">' +
      '<header class="wt-unit-head"><div class="wt-kicker">ユニット ' + (i + 1) + '</div><h2>' + escHtml(u.title) + '</h2></header>' +
      frag +
      '<details class="wt-fold wt-fulldiff"><summary>このユニットの全 diff（' + u.files.length + ' ファイル）</summary>' +
      u.files.map(p => '<details class="wt-fold"><summary><code>' + escHtml(p) + '</code> <span class="wt-muted">' + fileStat(p) + '</span></summary>' + fullDiff(p) + '</details>').join('') +
      '</details>' +
      '<div class="wt-unit-comment"><textarea class="u-comment" data-unit="' + escHtml(u.id) + '" rows="2" placeholder="このユニットへのコメント（判断の分岐点以外への指摘）"></textarea></div>' +
      '</section>');
  });
  const supp = [];
  if (data.supplement) supp.push(processFragment(readFragment(data.supplement, 'supplement'), 'supplement', ctx));
  if (data.mechanical && data.mechanical.length) {
    supp.push('<h3>機械的な変更</h3><p class="wt-muted">説明が要らないと判断した変更です。分類が誤っていると、実質的な変更がここに紛れます。</p>' +
      data.mechanical.map(g => {
        const total = g.files.reduce((s, p) => { const f = byPath.get(p); return s + (f ? f.adds + f.dels : 0); }, 0);
        return '<details class="wt-fold"><summary>' + escHtml(g.reason) + ' <span class="wt-muted">' + g.files.length + ' ファイル</span></summary>' +
          '<ul>' + g.files.map(p => '<li><code>' + escHtml(p) + '</code> <span class="wt-muted">' + fileStat(p) + '</span></li>').join('') + '</ul>' +
          (total <= MECHANICAL_DIFF_MAX_LINES ? g.files.map(fullDiff).join('') : '') + '</details>';
      }).join(''));
  }
  if (supp.length) body.push('<section id="supplement" class="wt-section"><h2>補足</h2>' + supp.join('') + '</section>');

  if (errors.length) die('断片 HTML の検査エラー:\n  - ' + errors.join('\n  - '));

  // メタ情報（統計は map を唯一の出所とする）
  const d = new Date(), pad = n => String(n).padStart(2, '0');
  const meta = {
    title: data.meta.title,
    note: data.meta.note || '',
    target: data.meta.target || map.target.label,
    command: '/review-walkthrough ' + map.target.spec,
    generated: data.meta.generated || (d.getFullYear() + '-' + pad(d.getMonth() + 1) + '-' + pad(d.getDate()) + ' ' + pad(d.getHours()) + ':' + pad(d.getMinutes())),
    stats: { files: map.totals.files, adds: map.totals.adds, dels: map.totals.dels },
    units: data.units.map(u => ({ id: u.id, title: u.title })),
  };
  const bodyHtml = body.join('\n');
  fs.writeFileSync(path.join(dataDir, 'body.html'), bodyHtml);
  const json = JSON.stringify(meta).replace(/</g, '\\u003c');
  // アーティファクトとして公開したときの一覧の名前は、スクリプトが書き換える前の <title> から取られる
  const html = tpl
    .replace(/<title>[^<]*<\/title>/, () => '<title>Walkthrough: ' + escHtml(meta.title) + '</title>')
    .replace(/\/\*__WALKTHROUGH_DATA__\*\/[\s\S]*?\/\*__WALKTHROUGH_DATA_END__\*\//, () => json)
    .replace('<!--__WALKTHROUGH_BODY__-->', () => bodyHtml);
  fs.mkdirSync(path.dirname(path.resolve(opts.out)), { recursive: true });
  fs.writeFileSync(opts.out, html);

  const mech = (data.mechanical || []).reduce((s, g) => s + g.files.length, 0);
  console.log('[review-walkthrough] 出力: ' + opts.out + '（' + Math.round(html.length / 1024) + 'KB）');
  console.log('ユニット ' + data.units.length + ' ・ 判断の分岐点 ' + decisions.size + ' ・ 機械的な変更 ' + mech + ' ファイル');
  console.log('組み立てた本文: ' + path.join(dataDir, 'body.html'));
  for (const w of warnings) warnOut(w);
}

/* ================= エントリポイント ================= */
const [cmd, ...rest] = process.argv.slice(2);
const opts = parseArgs(rest);
if (cmd === 'map') cmdMap(opts);
else if (cmd === 'render') cmdRender(opts);
else {
  console.error('使い方:\n  node build.mjs map [--target <spec>] [--out-dir <dir>]\n  node build.mjs render --data <data.json> --map <map.json> --out <out.html> [--template <path>] [--allow-uncovered]');
  process.exit(cmd ? 1 : 0);
}
