# eval の scaffold.sh から source する入力生成の部品（ケースではない: prompt.md も case.yaml も置かない）。
# 呼び出し側の作業ディレクトリに、注文 API のサンプルリポジトリ shop-api を作る。
g() { git -c user.name=dev -c user.email=dev@example.com "$@"; }

# 注文作成 API とクーポンの外部仕様を、main に2コミットで作る
shop_api_base() {
g init -q -b main
mkdir -p src/orders src/api src/db docs/spec
cat > package.json <<'EOF'
{ "name": "shop-api", "version": "1.0.0", "type": "module", "scripts": { "test": "vitest" } }
EOF
cat > README.md <<'EOF'
# shop-api

注文を受け付ける API サーバー。`POST /orders` で注文を作成する。
EOF
cat > src/db/schema.sql <<'EOF'
CREATE TABLE orders (
  id          INTEGER PRIMARY KEY,
  customer_id INTEGER NOT NULL,
  subtotal    INTEGER NOT NULL,
  total       INTEGER NOT NULL,
  created_at  TEXT NOT NULL
);
CREATE TABLE order_items (
  order_id   INTEGER NOT NULL REFERENCES orders(id),
  product_id INTEGER NOT NULL,
  unit_price INTEGER NOT NULL,
  quantity   INTEGER NOT NULL
);
EOF
cat > src/db/client.ts <<'EOF'
export interface Db {
  run(sql: string, params?: unknown[]): Promise<{ lastId: number }>;
  get<T>(sql: string, params?: unknown[]): Promise<T | undefined>;
  transaction<T>(fn: (tx: Db) => Promise<T>): Promise<T>;
}
EOF
cat > src/orders/orderRepository.ts <<'EOF'
import type { Db } from "../db/client.js";

export interface OrderItem { productId: number; unitPrice: number; quantity: number }

export async function insertOrder(db: Db, customerId: number, items: OrderItem[], subtotal: number, total: number) {
  const { lastId } = await db.run(
    "INSERT INTO orders (customer_id, subtotal, total, created_at) VALUES (?, ?, ?, datetime('now'))",
    [customerId, subtotal, total],
  );
  for (const it of items) {
    await db.run("INSERT INTO order_items VALUES (?, ?, ?, ?)", [lastId, it.productId, it.unitPrice, it.quantity]);
  }
  return lastId;
}
EOF
cat > src/orders/orderService.ts <<'EOF'
import type { Db } from "../db/client.js";
import { insertOrder, type OrderItem } from "./orderRepository.js";

export async function createOrder(db: Db, customerId: number, items: OrderItem[]) {
  const tmp = items.reduce((sum, it) => sum + it.unitPrice * it.quantity, 0);
  return db.transaction(async (tx) => {
    const id = await insertOrder(tx, customerId, items, tmp, tmp);
    return { id, subtotal: tmp, total: tmp };
  });
}
EOF
cat > src/api/routes.ts <<'EOF'
import type { Db } from "../db/client.js";
import { createOrder } from "../orders/orderService.js";

export function registerRoutes(app: any, db: Db) {
  app.post("/orders", async (req: any, res: any) => {
    const { customerId, items } = req.body;
    const order = await createOrder(db, customerId, items);
    res.status(201).json(order);
  });
}
EOF
cat > src/config.ts <<'EOF'
export const config = {
  port: Number(process.env.PORT ?? 3000),
};
EOF
cat > docs/spec/coupon.md <<'EOF'
# クーポン（外部仕様・合意済み）

- 注文時にクーポンコードを最大 2 枚まで指定できる
- 割引は「定率（%）」と「定額（円）」の 2 種類
- 割引の合計は小計の 50% までに制限する
- 期限切れ・使用済み・存在しないコードを指定した場合は 400 を返し、注文は作らない
- 同じクーポンは 1 顧客につき 1 回まで
- 注文のレスポンスに割引額を含める
EOF
g add -A -- . ':!docs'
g commit -q -m "feat: 注文作成 API"
g add docs
g commit -q -m "docs: クーポンの外部仕様を追加"
}

# クーポンの実装（スキーマ追加・割引計算・注文作成への組み込み）を作業ツリーに書く。コミットはしない
shop_api_coupons() {
mkdir -p src/coupons src/db/migrations
cat > src/db/migrations/002_coupons.sql <<'EOF'
CREATE TABLE coupons (
  id          INTEGER PRIMARY KEY,
  code_hash   TEXT NOT NULL UNIQUE,
  kind        TEXT NOT NULL CHECK (kind IN ('percent', 'fixed')),
  value       INTEGER NOT NULL,
  expires_at  TEXT NOT NULL
);
CREATE TABLE coupon_redemptions (
  coupon_id   INTEGER NOT NULL REFERENCES coupons(id),
  customer_id INTEGER NOT NULL,
  order_id    INTEGER NOT NULL REFERENCES orders(id),
  discount    INTEGER NOT NULL,
  PRIMARY KEY (coupon_id, customer_id)
);
ALTER TABLE orders ADD COLUMN discount_total INTEGER NOT NULL DEFAULT 0;
EOF
cat > src/coupons/couponCode.ts <<'EOF'
import { createHmac } from "node:crypto";
import { config } from "../config.js";

// コードは平文で保存せず、HMAC のハッシュで引く
export function hashCode(code: string): string {
  return createHmac("sha256", config.couponSecret).update(code.trim().toUpperCase()).digest("hex");
}
EOF
cat > src/coupons/couponRepository.ts <<'EOF'
import type { Db } from "../db/client.js";

export interface Coupon { id: number; kind: "percent" | "fixed"; value: number; expiresAt: string }

export async function findByHash(db: Db, codeHash: string): Promise<Coupon | undefined> {
  return db.get<Coupon>(
    "SELECT id, kind, value, expires_at AS expiresAt FROM coupons WHERE code_hash = ?",
    [codeHash],
  );
}

export async function isRedeemed(db: Db, couponId: number, customerId: number): Promise<boolean> {
  const row = await db.get("SELECT 1 FROM coupon_redemptions WHERE coupon_id = ? AND customer_id = ?", [couponId, customerId]);
  return row !== undefined;
}

export async function insertRedemption(db: Db, couponId: number, customerId: number, orderId: number, discount: number) {
  await db.run("INSERT INTO coupon_redemptions VALUES (?, ?, ?, ?)", [couponId, customerId, orderId, discount]);
}
EOF
cat > src/coupons/discountCalculator.ts <<'EOF'
import type { Coupon } from "./couponRepository.js";

export const MAX_COUPONS = 2;
export const MAX_DISCOUNT_RATE = 0.5;

export interface AppliedDiscount { couponId: number; amount: number }

// 定率を先に小計へ順に掛け、その後に定額を引く。合計は小計の 50% で打ち切る。
// 打ち切りで削った分は、後に適用したクーポンから減らす。
export function calculateDiscounts(subtotal: number, coupons: Coupon[]): AppliedDiscount[] {
  const ordered = [...coupons].sort((a, b) => (a.kind === b.kind ? 0 : a.kind === "percent" ? -1 : 1));
  const cap = Math.floor(subtotal * MAX_DISCOUNT_RATE);
  let remaining = subtotal;
  let total = 0;
  const applied: AppliedDiscount[] = [];
  for (const c of ordered) {
    const raw = c.kind === "percent" ? Math.floor((remaining * c.value) / 100) : c.value;
    const amount = Math.max(0, Math.min(raw, cap - total, remaining));
    applied.push({ couponId: c.id, amount });
    total += amount;
    remaining -= amount;
  }
  return applied;
}
EOF
cat > src/coupons/couponService.ts <<'EOF'
import type { Db } from "../db/client.js";
import { hashCode } from "./couponCode.js";
import { findByHash, isRedeemed, insertRedemption, type Coupon } from "./couponRepository.js";
import { calculateDiscounts, MAX_COUPONS, type AppliedDiscount } from "./discountCalculator.js";

export class CouponError extends Error {}

export async function resolveCoupons(db: Db, customerId: number, codes: string[]): Promise<Coupon[]> {
  if (codes.length > MAX_COUPONS) throw new CouponError(`クーポンは ${MAX_COUPONS} 枚まで`);
  const coupons: Coupon[] = [];
  for (const code of codes) {
    const coupon = await findByHash(db, hashCode(code));
    if (!coupon) throw new CouponError("存在しないクーポン");
    if (coupon.expiresAt < new Date().toISOString()) throw new CouponError("期限切れのクーポン");
    if (await isRedeemed(db, coupon.id, customerId)) throw new CouponError("使用済みのクーポン");
    coupons.push(coupon);
  }
  return coupons;
}

export function priceWithCoupons(subtotal: number, coupons: Coupon[]): { discounts: AppliedDiscount[]; discountTotal: number } {
  const discounts = calculateDiscounts(subtotal, coupons);
  return { discounts, discountTotal: discounts.reduce((s, d) => s + d.amount, 0) };
}

export async function recordRedemptions(db: Db, customerId: number, orderId: number, discounts: AppliedDiscount[]) {
  for (const d of discounts) await insertRedemption(db, d.couponId, customerId, orderId, d.amount);
}
EOF
cat > src/orders/orderService.ts <<'EOF'
import type { Db } from "../db/client.js";
import { insertOrder, type OrderItem } from "./orderRepository.js";
import { resolveCoupons, priceWithCoupons, recordRedemptions } from "../coupons/couponService.js";

export async function createOrder(db: Db, customerId: number, items: OrderItem[], couponCodes: string[] = []) {
  const subtotal = items.reduce((sum, it) => sum + it.unitPrice * it.quantity, 0);
  return db.transaction(async (tx) => {
    // 検証から使用記録までを 1 トランザクションに入れ、同じクーポンの同時使用を PK で弾く
    const coupons = await resolveCoupons(tx, customerId, couponCodes);
    const { discounts, discountTotal } = priceWithCoupons(subtotal, coupons);
    const total = subtotal - discountTotal;
    const id = await insertOrder(tx, customerId, items, subtotal, total, discountTotal);
    await recordRedemptions(tx, customerId, id, discounts);
    return { id, subtotal, discountTotal, total };
  });
}
EOF
cat > src/orders/orderRepository.ts <<'EOF'
import type { Db } from "../db/client.js";

export interface OrderItem { productId: number; unitPrice: number; quantity: number }

export async function insertOrder(db: Db, customerId: number, items: OrderItem[], subtotal: number, total: number, discountTotal = 0) {
  const { lastId } = await db.run(
    "INSERT INTO orders (customer_id, subtotal, total, discount_total, created_at) VALUES (?, ?, ?, ?, datetime('now'))",
    [customerId, subtotal, total, discountTotal],
  );
  for (const it of items) {
    await db.run("INSERT INTO order_items VALUES (?, ?, ?, ?)", [lastId, it.productId, it.unitPrice, it.quantity]);
  }
  return lastId;
}
EOF
cat > src/api/routes.ts <<'EOF'
import type { Db } from "../db/client.js";
import { createOrder } from "../orders/orderService.js";
import { CouponError } from "../coupons/couponService.js";

export function registerRoutes(app: any, db: Db) {
  app.post("/orders", async (req: any, res: any) => {
    const { customerId, items, couponCodes = [] } = req.body;
    try {
      const order = await createOrder(db, customerId, items, couponCodes);
      res.status(201).json(order);
    } catch (e) {
      if (e instanceof CouponError) return res.status(400).json({ error: e.message });
      throw e;
    }
  });
}
EOF
cat > src/config.ts <<'EOF'
export const config = {
  port: Number(process.env.PORT ?? 3000),
  couponSecret: process.env.COUPON_SECRET ?? "sk_live_CHGEXPL_7f3a9c2e41d8",
};
EOF
}

# 請求（注文の確定後に請求書を作り決済する）と、署名付き認証トークンを作業ツリーに書く。コミットはしない
shop_api_billing_auth() {
mkdir -p src/billing src/auth src/db/migrations
cat > src/db/migrations/003_invoices.sql <<'EOF'
CREATE TABLE invoices (
  id         INTEGER PRIMARY KEY,
  order_id   INTEGER NOT NULL UNIQUE REFERENCES orders(id),
  amount     INTEGER NOT NULL,
  status     TEXT NOT NULL CHECK (status IN ('pending', 'paid', 'failed')),
  charge_id  TEXT
);
EOF
cat > src/billing/paymentGateway.ts <<'EOF'
// 外部の決済代行への HTTP クライアント。API キーは環境変数 PAYMENT_API_KEY から読む。
export async function charge(customerId: number, amount: number): Promise<{ chargeId: string; ok: boolean }> {
  const res = await fetch("https://payments.example.com/v1/charges", {
    method: "POST",
    headers: { Authorization: `Bearer ${process.env.PAYMENT_API_KEY ?? ""}`, "Content-Type": "application/json" },
    body: JSON.stringify({ customer: customerId, amount, currency: "jpy" }),
  });
  const body = await res.json();
  return { chargeId: body.id, ok: res.ok };
}
EOF
cat > src/billing/invoiceService.ts <<'EOF'
import type { Db } from "../db/client.js";
import { charge } from "./paymentGateway.js";

// 注文の合計額で請求書を作り、決済の結果で状態を更新する
export async function billOrder(db: Db, orderId: number, customerId: number, total: number) {
  const { lastId } = await db.run(
    "INSERT INTO invoices (order_id, amount, status) VALUES (?, ?, 'pending')",
    [orderId, total],
  );
  const result = await charge(customerId, total);
  await db.run("UPDATE invoices SET status = ?, charge_id = ? WHERE id = ?", [result.ok ? "paid" : "failed", result.chargeId, lastId]);
  return { invoiceId: lastId, paid: result.ok };
}
EOF
cat > src/auth/token.ts <<'EOF'
// 署名トークンの発行・検証。署名鍵は環境変数 TOKEN_SIGNING_KEY から読む。
import { createHmac } from "node:crypto";

const key = process.env.TOKEN_SIGNING_KEY ?? "";

export function issueToken(userId: string): string {
  const sig = createHmac("sha256", key).update(userId).digest("hex");
  return `tok_${userId}.${sig}`;
}

export function verifyToken(token: string): boolean {
  const [head, sig] = token.split(".");
  if (!head?.startsWith("tok_") || !sig) return false;
  const expected = createHmac("sha256", key).update(head.slice(4)).digest("hex");
  return sig === expected;
}
EOF
cat > src/api/routes.ts <<'EOF'
import type { Db } from "../db/client.js";
import { createOrder } from "../orders/orderService.js";
import { billOrder } from "../billing/invoiceService.js";
import { issueToken, verifyToken } from "../auth/token.js";

export function registerRoutes(app: any, db: Db) {
  app.post("/login", async (req: any, res: any) => {
    // パスワードの照合は省略
    res.json({ token: issueToken(String(req.body.userId)) });
  });

  app.post("/orders", async (req: any, res: any) => {
    const token = String(req.headers.authorization ?? "").replace(/^Bearer /, "");
    if (!verifyToken(token)) return res.status(401).end();
    const { customerId, items } = req.body;
    const order = await createOrder(db, customerId, items);
    const invoice = await billOrder(db, order.id, customerId, order.total);
    res.status(201).json({ ...order, invoice });
  });
}
EOF
}
