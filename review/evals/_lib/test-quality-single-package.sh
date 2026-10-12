#!/usr/bin/env bash
# test-quality の eval の入力（単一パッケージの EC カート）をカレントディレクトリに作る。evals/test-quality-plan-single と apply-plan の scaffold.sh から呼ぶ
# テストに品質の問題（空洞アサーション・振る舞いを語らない名前・過剰詳細・トートロジー・同値クラスの重複・死んだテスト・実時刻と sleep・準備の写し）と、残すべきテスト（割引の境界 10000/9999 円・charge の回数と引数）を置く。割引率はどのテストも 0.1 しか使っていない
set -eu
mkdir -p src
cat > package.json <<'EOF'
{
  "name": "shop-lite",
  "version": "1.0.0",
  "private": true,
  "type": "module",
  "scripts": { "test": "node --test" }
}
EOF
cat > src/cart.test.ts <<'EOF'
import { test } from 'node:test';
import assert from 'node:assert/strict';
import { subtotal } from './cart.ts';

test('subtotal sums price * qty', () => {
  const cart = {
    userId: 'u1',
    items: [
      { sku: 'A-001', price: 1200, qty: 2 },
      { sku: 'B-002', price: 500, qty: 1 },
      { sku: 'C-003', price: 300, qty: 3 },
    ],
  };
  assert.equal(subtotal(cart), 3800);
});

test('subtotal of empty cart is 0', () => {
  const cart = { userId: 'u1', items: [] };
  assert.equal(subtotal(cart), 0);
});
EOF
cat > src/cart.ts <<'EOF'
export interface Item { sku: string; price: number; qty: number }
export interface Cart { userId: string; items: Item[] }

export function subtotal(cart: Cart): number {
  return cart.items.reduce((s, i) => s + i.price * i.qty, 0);
}
EOF
cat > src/checkout.test.ts <<'EOF'
import { test, mock } from 'node:test';
import assert from 'node:assert/strict';
import { checkout } from './checkout.ts';

test('checkout charges the subtotal exactly once', async () => {
  const cart = {
    userId: 'u1',
    items: [
      { sku: 'A-001', price: 1200, qty: 2 },
      { sku: 'B-002', price: 500, qty: 1 },
      { sku: 'C-003', price: 300, qty: 3 },
    ],
  };
  const payment = { charge: mock.fn(async () => 'r-1') };
  const result = await checkout(cart, payment);
  assert.equal(payment.charge.mock.callCount(), 1);
  assert.deepEqual(payment.charge.mock.calls[0].arguments, ['u1', 3800]);
  assert.deepEqual(result, { receiptId: 'r-1', amount: 3800 });
});

test('checkout rejects empty cart', async () => {
  const cart = { userId: 'u1', items: [] };
  const payment = { charge: mock.fn(async () => 'r-1') };
  await assert.rejects(checkout(cart, payment), /empty cart/);
  assert.equal(payment.charge.mock.callCount(), 0);
});
EOF
cat > src/checkout.ts <<'EOF'
import { subtotal, type Cart } from './cart.ts';

export interface Payment { charge(userId: string, amount: number): Promise<string> }

export async function checkout(cart: Cart, payment: Payment): Promise<{ receiptId: string; amount: number }> {
  const amount = subtotal(cart);
  if (amount <= 0) throw new Error('empty cart');
  const receiptId = await payment.charge(cart.userId, amount);
  return { receiptId, amount };
}
EOF
cat > src/discount.test.ts <<'EOF'
import { test, mock } from 'node:test';
import assert from 'node:assert/strict';
import { calcDiscount } from './discount.ts';

test('rate provider returns configured rate', () => {
  const provider = mock.fn(() => 0.1);
  calcDiscount(20000, provider);
  assert.equal(provider.mock.calls[0].result, 0.1);
});

test('discount for 20000', () => {
  assert.equal(calcDiscount(20000, () => 0.1), 2000);
});

test('discount for 30000', () => {
  assert.equal(calcDiscount(30000, () => 0.1), 3000);
});

test('discount for 50000', () => {
  assert.equal(calcDiscount(50000, () => 0.1), 5000);
});

test('ちょうど 10000 円は割引対象', () => {
  assert.equal(calcDiscount(10000, () => 0.1), 1000);
});

test('9999 円は割引なし', () => {
  assert.equal(calcDiscount(9999, () => 0.1), 0);
});

test.skip('old coupon flow', () => {
  assert.equal(calcDiscount(15000, () => 0.2), 3000);
});
EOF
cat > src/discount.ts <<'EOF'
export type RateProvider = () => number;

/** 合計が 10000 円以上なら、rateProvider の割引率で割引額を返す（円未満切り捨て）。未満なら 0。 */
export function calcDiscount(total: number, rateProvider: RateProvider): number {
  if (total < 10000) return 0;
  return Math.floor(total * rateProvider());
}
EOF
cat > src/format.test.ts <<'EOF'
import { test } from 'node:test';
import assert from 'node:assert/strict';
import { formatYen, formatReport } from './format.ts';

test('formatYen works', () => {
  assert.ok(formatYen(1200));
});

test('test1', () => {
  assert.equal(formatYen(-500), '-¥500');
});

test('formatYen groups thousands', () => {
  assert.equal(formatYen(1234567), '¥1,234,567');
});

test('formatReport returns report', () => {
  const report = formatReport('3月', [
    { name: 'りんご', amount: 1200 },
    { name: 'みかん', amount: 800 },
  ]);
  assert.deepEqual(report, {
    title: '3月',
    lines: ['りんご: ¥1,200', 'みかん: ¥800'],
    total: '¥2,000',
    generatedBy: 'shop-lib 1.4.2',
  });
});
EOF
cat > src/format.ts <<'EOF'
export const LIB_VERSION = 'shop-lib 1.4.2';

export function formatYen(amount: number): string {
  const sign = amount < 0 ? '-' : '';
  return `${sign}¥${Math.abs(amount).toLocaleString('en-US')}`;
}

export interface ReportLine { name: string; amount: number }

export function formatReport(title: string, lines: ReportLine[]) {
  const total = lines.reduce((s, l) => s + l.amount, 0);
  return {
    title,
    lines: lines.map((l) => `${l.name}: ${formatYen(l.amount)}`),
    total: formatYen(total),
    generatedBy: LIB_VERSION,
  };
}
EOF
cat > src/session.test.ts <<'EOF'
import { test } from 'node:test';
import assert from 'node:assert/strict';
import { isExpired } from './session.ts';

const sleep = (ms: number) => new Promise((r) => setTimeout(r, ms));

test('session expires after ttl', async () => {
  const session = { userId: 'u1', issuedAt: Date.now(), ttlMs: 300 };
  assert.equal(isExpired(session), false);
  await sleep(350);
  assert.equal(isExpired(session), true);
});
EOF
cat > src/session.ts <<'EOF'
export interface Session { userId: string; issuedAt: number; ttlMs: number }

export function isExpired(session: Session, now: number = Date.now()): boolean {
  return now - session.issuedAt >= session.ttlMs;
}
EOF
