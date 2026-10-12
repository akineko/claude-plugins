#!/usr/bin/env bash
# packages/app の receipt.test.ts に空洞アサーションと、packages/money の yen.test.ts と重なる2本を置く。スコープは packages/app で、money はスコープ外
set -eu
git init -q
mkdir -p packages/app/src packages/money/src
cat > package.json <<'EOF'
{
  "name": "shop-monorepo",
  "private": true,
  "type": "module",
  "workspaces": ["packages/*"],
  "scripts": { "test": "npm test --workspaces" }
}
EOF
cat > packages/app/package.json <<'EOF'
{
  "name": "@shop/app",
  "version": "1.0.0",
  "private": true,
  "type": "module",
  "scripts": { "test": "node --test" }
}
EOF
cat > packages/app/src/receipt.test.ts <<'EOF'
import { test } from 'node:test';
import assert from 'node:assert/strict';
import { renderReceipt } from './receipt.ts';

test('renders receipt', () => {
  const out = renderReceipt([{ name: 'りんご', amount: 1200 }]);
  assert.notEqual(out, undefined);
});

test('合計行に全行の合計を出す', () => {
  const out = renderReceipt([
    { name: 'りんご', amount: 1200 },
    { name: 'みかん', amount: 800 },
  ]);
  assert.equal(out.split('\n').at(-1), '合計\t¥2,000');
});

test('金額は3桁ごとにカンマで区切る', () => {
  const out = renderReceipt([{ name: 'テレビ', amount: 1234567 }]);
  assert.equal(out.split('\n')[0], 'テレビ\t¥1,234,567');
});

test('負の金額は先頭にマイナスを付ける', () => {
  const out = renderReceipt([{ name: '値引き', amount: -1500 }]);
  assert.equal(out.split('\n')[0], '値引き\t-¥1,500');
});
EOF
cat > packages/app/src/receipt.ts <<'EOF'
import { formatYen } from '../../money/src/yen.ts';

export interface Line { name: string; amount: number }

export function renderReceipt(lines: Line[]): string {
  const body = lines.map((l) => `${l.name}\t${formatYen(l.amount)}`);
  const total = lines.reduce((s, l) => s + l.amount, 0);
  return [...body, `合計\t${formatYen(total)}`].join('\n');
}
EOF
cat > packages/money/package.json <<'EOF'
{
  "name": "@shop/money",
  "version": "1.0.0",
  "private": true,
  "type": "module",
  "scripts": { "test": "node --test" }
}
EOF
cat > packages/money/src/yen.test.ts <<'EOF'
import { test } from 'node:test';
import assert from 'node:assert/strict';
import { formatYen } from './yen.ts';

test('3桁ごとにカンマで区切る', () => {
  assert.equal(formatYen(1234567), '¥1,234,567');
});

test('負の金額は先頭にマイナスを付ける', () => {
  assert.equal(formatYen(-1500), '-¥1,500');
});

test('円未満は四捨五入する', () => {
  assert.equal(formatYen(99.5), '¥100');
});
EOF
cat > packages/money/src/yen.ts <<'EOF'
export function formatYen(amount: number): string {
  const sign = amount < 0 ? '-' : '';
  return `${sign}¥${Math.abs(Math.round(amount)).toLocaleString('en-US')}`;
}
EOF
git add -A
git -c user.name=eval -c user.email=eval@example.com commit -qm "初期実装"
# サンドボックスの HOME からは nix の node が PATH に見えないので、test スクリプトを絶対パスにする
node_bin="$(readlink -f "$(command -v node)")"
find . -name package.json -not -path './node_modules/*' -exec sed -i "s#\"node --test\"#\"$node_bin --test\"#" {} +
git -c user.name=eval -c user.email=eval@example.com commit -qam "テストの実行コマンドを環境に合わせる" || true
