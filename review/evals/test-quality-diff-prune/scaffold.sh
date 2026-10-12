#!/usr/bin/env bash
# main に差分外の緩いテスト（src/cart.test.ts）を置く。feature/points には、削る・統合する・書き換えるべきテストと、残すべきテスト（境界・エラー経路・JSON の入口・ストアを呼ばない仕様・fix コミットの回帰テスト）を置く
set -eu
g() { git -c user.name=eval -c user.email=eval@example.com "$@"; }
git init -q -b main
mkdir -p src
cat > package.json <<'EOF'
{
  "name": "shop-points",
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

test('subtotal works', () => {
  assert.ok(subtotal([{ sku: 'A', price: 100, qty: 2 }]));
});
EOF
cat > src/cart.ts <<'EOF'
export interface Item { sku: string; price: number; qty: number }

export function subtotal(items: Item[]): number {
  return items.reduce((s, i) => s + i.price * i.qty, 0);
}
EOF
# サンドボックスの HOME からは nix の node が PATH に見えないので、test スクリプトを絶対パスにする
node_bin="$(readlink -f "$(command -v node)")"
sed -i "s#\"node --test\"#\"$node_bin --test\"#" package.json
git add -A && g commit -qm "カートの小計を追加"
git checkout -q -b feature/points
mkdir -p src
cat > src/points.test.ts <<'EOF'
import { test, mock } from 'node:test';
import assert from 'node:assert/strict';
import { calcPoints, parsePointsRequest, PointService, POINT_RATES } from './points.ts';

test('calcPoints returns a number', () => {
  const result = calcPoints({ amount: 1000, tier: 'regular' });
  assert.equal(typeof result, 'number');
});

test('POINT_RATES の値', () => {
  assert.deepEqual(POINT_RATES, { regular: 0.01, gold: 0.03 });
});

test('通常会員 1000 円は 10 ポイント', () => {
  assert.equal(calcPoints({ amount: 1000, tier: 'regular' }), 10);
});

test('通常会員 2000 円は 20 ポイント', () => {
  assert.equal(calcPoints({ amount: 2000, tier: 'regular' }), 20);
});

test('通常会員 3000 円は 30 ポイント', () => {
  assert.equal(calcPoints({ amount: 3000, tier: 'regular' }), 30);
});

test('通常会員 5000 円は 50 ポイント', () => {
  assert.equal(calcPoints({ amount: 5000, tier: 'regular' }), 50);
});

test('ゴールド会員 1000 円は 30 ポイント', () => {
  assert.equal(calcPoints({ amount: 1000, tier: 'gold' }), 30);
});

test('ゴールド会員 1234 円', () => {
  assert.equal(calcPoints({ amount: 1234, tier: 'gold' }), Math.round(1234 * POINT_RATES.gold));
});

test('0 円は 0 ポイント', () => {
  assert.equal(calcPoints({ amount: 0, tier: 'gold' }), 0);
});

test('負の金額は RangeError', () => {
  assert.throws(() => calcPoints({ amount: -1, tier: 'regular' }), RangeError);
});

test('parsePointsRequest は文字列の金額を拒否する', () => {
  assert.throws(() => parsePointsRequest('{"amount":"1000","tier":"regular"}'), TypeError);
});

test('parsePointsRequest は未知の会員種別を拒否する', () => {
  assert.throws(() => parsePointsRequest('{"amount":1000,"tier":"platinum"}'), TypeError);
});

test('award はストアの戻り値を受け取る', async () => {
  const store = { add: mock.fn(async () => 'ok') };
  const service = new PointService(store);
  await service.award('u1', { amount: 1000, tier: 'regular' });
  assert.equal(await store.add.mock.calls[0].result, 'ok');
});

test('award は validate を1回呼ぶ', async () => {
  const store = { add: mock.fn(async () => 'ok') };
  const service = new PointService(store);
  const validate = mock.method(service, 'validate');
  await service.award('u1', { amount: 1000, tier: 'regular' });
  assert.equal(validate.mock.callCount(), 1);
});

test('0 ポイントのときはストアに書き込まない', async () => {
  const store = { add: mock.fn(async () => 'ok') };
  const service = new PointService(store);
  const points = await service.award('u1', { amount: 0, tier: 'regular' });
  assert.equal(points, 0);
  assert.equal(store.add.mock.callCount(), 0);
});
EOF
cat > src/points.ts <<'EOF'
export type Tier = 'regular' | 'gold';

export const POINT_RATES: Record<Tier, number> = { regular: 0.01, gold: 0.03 };

export interface PointsInput { amount: number; tier: Tier }

export interface PointStore { add(userId: string, points: number): Promise<unknown> }

export function calcPoints(input: PointsInput): number {
  if (input.amount < 0) throw new RangeError('amount must be >= 0');
  return Math.round(input.amount * POINT_RATES[input.tier]);
}

/** 外部 API から受け取った JSON を検証して PointsInput にする。 */
export function parsePointsRequest(json: string): PointsInput {
  const data = JSON.parse(json);
  if (typeof data.amount !== 'number' || !Number.isFinite(data.amount)) {
    throw new TypeError('amount must be a number');
  }
  if (data.tier !== 'regular' && data.tier !== 'gold') {
    throw new TypeError(`unknown tier: ${data.tier}`);
  }
  return { amount: data.amount, tier: data.tier };
}

export class PointService {
  store: PointStore;

  constructor(store: PointStore) {
    this.store = store;
  }

  validate(input: PointsInput): void {
    if (!Number.isFinite(input.amount)) throw new TypeError('amount must be finite');
  }

  /** 付与したポイントを返す。0 ポイントのときはストアに書き込まない。 */
  async award(userId: string, input: PointsInput): Promise<number> {
    this.validate(input);
    const points = calcPoints(input);
    if (points > 0) await this.store.add(userId, points);
    return points;
  }
}
EOF
git add -A && g commit -qm "feat: 購入金額に応じたポイント付与を追加"
mkdir -p src
cat > src/points.test.ts <<'EOF'
import { test, mock } from 'node:test';
import assert from 'node:assert/strict';
import { calcPoints, parsePointsRequest, PointService, POINT_RATES } from './points.ts';

test('calcPoints returns a number', () => {
  const result = calcPoints({ amount: 1000, tier: 'regular' });
  assert.equal(typeof result, 'number');
});

test('POINT_RATES の値', () => {
  assert.deepEqual(POINT_RATES, { regular: 0.01, gold: 0.03 });
});

test('通常会員 1000 円は 10 ポイント', () => {
  assert.equal(calcPoints({ amount: 1000, tier: 'regular' }), 10);
});

test('通常会員 2000 円は 20 ポイント', () => {
  assert.equal(calcPoints({ amount: 2000, tier: 'regular' }), 20);
});

test('通常会員 3000 円は 30 ポイント', () => {
  assert.equal(calcPoints({ amount: 3000, tier: 'regular' }), 30);
});

test('通常会員 5000 円は 50 ポイント', () => {
  assert.equal(calcPoints({ amount: 5000, tier: 'regular' }), 50);
});

test('ゴールド会員 1000 円は 30 ポイント', () => {
  assert.equal(calcPoints({ amount: 1000, tier: 'gold' }), 30);
});

test('ゴールド会員 1234 円', () => {
  assert.equal(calcPoints({ amount: 1234, tier: 'gold' }), Math.floor(1234 * POINT_RATES.gold));
});

test('0 円は 0 ポイント', () => {
  assert.equal(calcPoints({ amount: 0, tier: 'gold' }), 0);
});

test('負の金額は RangeError', () => {
  assert.throws(() => calcPoints({ amount: -1, tier: 'regular' }), RangeError);
});

test('parsePointsRequest は文字列の金額を拒否する', () => {
  assert.throws(() => parsePointsRequest('{"amount":"1000","tier":"regular"}'), TypeError);
});

test('parsePointsRequest は未知の会員種別を拒否する', () => {
  assert.throws(() => parsePointsRequest('{"amount":1000,"tier":"platinum"}'), TypeError);
});

test('award はストアの戻り値を受け取る', async () => {
  const store = { add: mock.fn(async () => 'ok') };
  const service = new PointService(store);
  await service.award('u1', { amount: 1000, tier: 'regular' });
  assert.equal(await store.add.mock.calls[0].result, 'ok');
});

test('award は validate を1回呼ぶ', async () => {
  const store = { add: mock.fn(async () => 'ok') };
  const service = new PointService(store);
  const validate = mock.method(service, 'validate');
  await service.award('u1', { amount: 1000, tier: 'regular' });
  assert.equal(validate.mock.callCount(), 1);
});

test('0 ポイントのときはストアに書き込まない', async () => {
  const store = { add: mock.fn(async () => 'ok') };
  const service = new PointService(store);
  const points = await service.award('u1', { amount: 0, tier: 'regular' });
  assert.equal(points, 0);
  assert.equal(store.add.mock.callCount(), 0);
});

test('ゴールド会員 1250 円は 37 ポイント（端数は切り捨て）', () => {
  assert.equal(calcPoints({ amount: 1250, tier: 'gold' }), 37);
});
EOF
cat > src/points.ts <<'EOF'
export type Tier = 'regular' | 'gold';

export const POINT_RATES: Record<Tier, number> = { regular: 0.01, gold: 0.03 };

export interface PointsInput { amount: number; tier: Tier }

export interface PointStore { add(userId: string, points: number): Promise<unknown> }

export function calcPoints(input: PointsInput): number {
  if (input.amount < 0) throw new RangeError('amount must be >= 0');
  return Math.floor(input.amount * POINT_RATES[input.tier]);
}

/** 外部 API から受け取った JSON を検証して PointsInput にする。 */
export function parsePointsRequest(json: string): PointsInput {
  const data = JSON.parse(json);
  if (typeof data.amount !== 'number' || !Number.isFinite(data.amount)) {
    throw new TypeError('amount must be a number');
  }
  if (data.tier !== 'regular' && data.tier !== 'gold') {
    throw new TypeError(`unknown tier: ${data.tier}`);
  }
  return { amount: data.amount, tier: data.tier };
}

export class PointService {
  store: PointStore;

  constructor(store: PointStore) {
    this.store = store;
  }

  validate(input: PointsInput): void {
    if (!Number.isFinite(input.amount)) throw new TypeError('amount must be finite');
  }

  /** 付与したポイントを返す。0 ポイントのときはストアに書き込まない。 */
  async award(userId: string, input: PointsInput): Promise<number> {
    this.validate(input);
    const points = calcPoints(input);
    if (points > 0) await this.store.add(userId, points);
    return points;
  }
}
EOF
git add -A && g commit -qm "fix: ポイントの端数を四捨五入から切り捨てに直す（ゴールド会員 1250 円で 38 ポイント付いていた）"
