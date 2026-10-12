#!/usr/bin/env bash
# 6ファイルにテストの穴を置く（charge・refund・session はテストが無い、cart・rates は境界とエラーが未検証、stock は toBeDefined だけ）。src/utils/format.ts（検証済み）と src/catalog/product.ts（自明な getter）は陰性コントロール
set -eu
git init -q
mkdir -p src/auth src/cart src/catalog src/inventory src/payments src/shipping src/utils
cat > README.md <<'EOF'
# shop-lite

Minimal e-commerce backend modules: payments, auth sessions, cart, inventory, shipping.
Written in TypeScript. Tests are co-located `*.test.ts` files next to each module.
Run `npm test` (vitest) after installing dev dependencies.
EOF
cat > package.json <<'EOF'
{
  "name": "shop-lite",
  "version": "0.1.0",
  "private": true,
  "type": "module",
  "scripts": {
    "test": "vitest run"
  },
  "devDependencies": {
    "typescript": "^5.5.4",
    "vitest": "^2.1.9"
  }
}
EOF
cat > tsconfig.json <<'EOF'
{
  "compilerOptions": {
    "target": "ES2022",
    "module": "ESNext",
    "moduleResolution": "bundler",
    "strict": true,
    "skipLibCheck": true,
    "noEmit": true
  },
  "include": ["src"]
}
EOF
cat > src/auth/session.ts <<'EOF'
export const CLOCK_SKEW_TOLERANCE_MS = 30_000;

export interface Session {
  token: string;
  userId: string;
  issuedAt: number;
  expiresAt: number;
}

export function createSession(
  userId: string,
  ttlMs: number,
  now: number = Date.now(),
): Session {
  if (ttlMs <= 0) {
    throw new Error(`ttlMs must be positive, got ${ttlMs}`);
  }
  return {
    token: `sess_${userId}_${now.toString(36)}`,
    userId,
    issuedAt: now,
    expiresAt: now + ttlMs,
  };
}

export function isSessionValid(session: Session, now: number = Date.now()): boolean {
  // Tokens issued by a server slightly ahead of us are accepted within the skew window.
  if (session.issuedAt > now + CLOCK_SKEW_TOLERANCE_MS) {
    return false;
  }
  // A session expiring exactly at `now` counts as expired.
  return now < session.expiresAt;
}

export function remainingTtlMs(session: Session, now: number = Date.now()): number {
  return Math.max(0, session.expiresAt - now);
}

export function refreshSession(
  session: Session,
  ttlMs: number,
  now: number = Date.now(),
): Session {
  if (!isSessionValid(session, now)) {
    throw new Error(`session for user ${session.userId} has expired and cannot be refreshed`);
  }
  return createSession(session.userId, ttlMs, now);
}
EOF
cat > src/cart/cart.test.ts <<'EOF'
import { describe, expect, it } from "vitest";
import { Cart } from "./cart";

describe("Cart", () => {
  it("adds a single item", () => {
    const cart = new Cart();
    cart.addItem("prod-1", 1200, 1);
    expect(cart.list()).toEqual([
      { productId: "prod-1", unitPrice: 1200, quantity: 1 },
    ]);
  });

  it("calculates the subtotal across items", () => {
    const cart = new Cart();
    cart.addItem("prod-1", 1200, 2);
    cart.addItem("prod-2", 800, 1);
    expect(cart.subtotal()).toBe(3200);
  });

  it("removes an item", () => {
    const cart = new Cart();
    cart.addItem("prod-1", 1200, 1);
    cart.removeItem("prod-1");
    expect(cart.list()).toEqual([]);
  });
});
EOF
cat > src/cart/cart.ts <<'EOF'
export const MAX_ITEMS_PER_CART = 100;

export interface CartItem {
  productId: string;
  unitPrice: number;
  quantity: number;
}

export class Cart {
  private items = new Map<string, CartItem>();

  addItem(productId: string, unitPrice: number, quantity: number): void {
    if (!Number.isInteger(quantity) || quantity <= 0) {
      throw new Error(`quantity must be a positive integer, got ${quantity}`);
    }
    if (this.totalQuantity() + quantity > MAX_ITEMS_PER_CART) {
      throw new Error(`cart cannot hold more than ${MAX_ITEMS_PER_CART} items`);
    }
    const existing = this.items.get(productId);
    if (existing) {
      existing.quantity += quantity;
      return;
    }
    this.items.set(productId, { productId, unitPrice, quantity });
  }

  removeItem(productId: string): void {
    if (!this.items.delete(productId)) {
      throw new Error(`product ${productId} is not in the cart`);
    }
  }

  updateQuantity(productId: string, quantity: number): void {
    const item = this.items.get(productId);
    if (!item) {
      throw new Error(`product ${productId} is not in the cart`);
    }
    if (!Number.isInteger(quantity) || quantity <= 0) {
      throw new Error(`quantity must be a positive integer, got ${quantity}`);
    }
    if (this.totalQuantity() - item.quantity + quantity > MAX_ITEMS_PER_CART) {
      throw new Error(`cart cannot hold more than ${MAX_ITEMS_PER_CART} items`);
    }
    item.quantity = quantity;
  }

  totalQuantity(): number {
    let total = 0;
    for (const item of this.items.values()) {
      total += item.quantity;
    }
    return total;
  }

  subtotal(): number {
    let total = 0;
    for (const item of this.items.values()) {
      total += item.unitPrice * item.quantity;
    }
    return total;
  }

  list(): CartItem[] {
    return [...this.items.values()].map((item) => ({ ...item }));
  }
}
EOF
cat > src/catalog/product.ts <<'EOF'
export type ProductCategory = "electronics" | "books" | "food" | "apparel";

export interface Product {
  id: string;
  name: string;
  priceJpy: number;
  category: ProductCategory;
  tags: readonly string[];
}

export function displayName(product: Product): string {
  return `${product.name} [${product.category}]`;
}

export function hasTag(product: Product, tag: string): boolean {
  return product.tags.includes(tag);
}

export function isFoodItem(product: Product): boolean {
  return product.category === "food";
}
EOF
cat > src/inventory/stock.test.ts <<'EOF'
import { describe, expect, it } from "vitest";
import { StockLedger } from "./stock";

describe("StockLedger", () => {
  it("registers stock", () => {
    const ledger = new StockLedger();
    const record = ledger.register("SKU-100", 20);
    expect(record).toBeDefined();
  });

  it("returns a record for a registered sku", () => {
    const ledger = new StockLedger();
    ledger.register("SKU-100", 20);
    const record = ledger.getRecord("SKU-100");
    expect(record).toBeDefined();
  });

  it("creates a reservation", () => {
    const ledger = new StockLedger();
    ledger.register("SKU-100", 20);
    const reservation = ledger.reserve("order-1", "SKU-100", 5);
    expect(reservation).toBeDefined();
  });
});
EOF
cat > src/inventory/stock.ts <<'EOF'
export interface StockRecord {
  sku: string;
  available: number;
  reserved: number;
}

export interface Reservation {
  id: string;
  sku: string;
  quantity: number;
  orderId: string;
}

export class StockLedger {
  private records = new Map<string, StockRecord>();
  private reservations = new Map<string, Reservation>();
  private nextReservationId = 1;

  register(sku: string, quantity: number): StockRecord {
    if (quantity < 0) {
      throw new Error(`initial quantity must not be negative, got ${quantity}`);
    }
    const record: StockRecord = { sku, available: quantity, reserved: 0 };
    this.records.set(sku, record);
    return record;
  }

  getRecord(sku: string): StockRecord | undefined {
    const record = this.records.get(sku);
    return record ? { ...record } : undefined;
  }

  reserve(orderId: string, sku: string, quantity: number): Reservation {
    const record = this.records.get(sku);
    if (!record) {
      throw new Error(`unknown sku: ${sku}`);
    }
    if (!Number.isInteger(quantity) || quantity <= 0) {
      throw new Error(`reserve quantity must be a positive integer, got ${quantity}`);
    }
    if (record.available < quantity) {
      throw new Error(
        `insufficient stock for ${sku}: requested ${quantity}, available ${record.available}`,
      );
    }
    record.available -= quantity;
    record.reserved += quantity;
    const reservation: Reservation = {
      id: `rsv-${this.nextReservationId++}`,
      sku,
      quantity,
      orderId,
    };
    this.reservations.set(reservation.id, reservation);
    return reservation;
  }

  release(reservationId: string): void {
    const reservation = this.reservations.get(reservationId);
    if (!reservation) {
      throw new Error(`unknown reservation: ${reservationId}`);
    }
    const record = this.records.get(reservation.sku);
    if (record) {
      record.available += reservation.quantity;
      record.reserved -= reservation.quantity;
    }
    this.reservations.delete(reservationId);
  }

  commit(reservationId: string): void {
    const reservation = this.reservations.get(reservationId);
    if (!reservation) {
      throw new Error(`unknown reservation: ${reservationId}`);
    }
    const record = this.records.get(reservation.sku);
    if (record) {
      record.reserved -= reservation.quantity;
    }
    this.reservations.delete(reservationId);
  }
}
EOF
cat > src/payments/charge.ts <<'EOF'
export type Currency = "JPY" | "USD";

export interface Coupon {
  code: string;
  percentOff: number;
  maxDiscount?: number;
}

export interface ChargeInput {
  unitPrice: number;
  quantity: number;
  currency: Currency;
  taxRate: number;
  coupon?: Coupon;
}

export interface ChargeBreakdown {
  subtotal: number;
  discount: number;
  taxableAmount: number;
  tax: number;
  total: number;
}

function roundForCurrency(amount: number, currency: Currency): number {
  if (currency === "JPY") {
    return Math.round(amount);
  }
  return Math.round(amount * 100) / 100;
}

export function calculateCharge(input: ChargeInput): ChargeBreakdown {
  const { unitPrice, quantity, currency, taxRate, coupon } = input;

  if (!Number.isInteger(quantity) || quantity <= 0) {
    throw new Error(`quantity must be a positive integer, got ${quantity}`);
  }
  if (unitPrice < 0) {
    throw new Error(`unitPrice must not be negative, got ${unitPrice}`);
  }
  if (taxRate < 0 || taxRate > 1) {
    throw new Error(`taxRate must be between 0 and 1, got ${taxRate}`);
  }

  const subtotal = roundForCurrency(unitPrice * quantity, currency);

  let discount = 0;
  if (coupon) {
    if (coupon.percentOff < 0 || coupon.percentOff > 100) {
      throw new Error(`coupon ${coupon.code} has invalid percentOff: ${coupon.percentOff}`);
    }
    discount = subtotal * (coupon.percentOff / 100);
    if (coupon.maxDiscount !== undefined && discount > coupon.maxDiscount) {
      discount = coupon.maxDiscount;
    }
    discount = roundForCurrency(discount, currency);
  }

  const taxableAmount = subtotal - discount;
  const tax = roundForCurrency(taxableAmount * taxRate, currency);
  const total = roundForCurrency(taxableAmount + tax, currency);

  return { subtotal, discount, taxableAmount, tax, total };
}
EOF
cat > src/payments/refund.ts <<'EOF'
export type ChargeStatus = "captured" | "partially_refunded" | "refunded";
export type AccountStatus = "active" | "closed";

export interface ChargeRecord {
  id: string;
  amount: number;
  refundedAmount: number;
  status: ChargeStatus;
}

export interface Account {
  id: string;
  status: AccountStatus;
}

export interface RefundResult {
  chargeId: string;
  refundedNow: number;
  remainingRefundable: number;
  status: ChargeStatus;
}

export function refundableAmount(charge: ChargeRecord): number {
  return charge.amount - charge.refundedAmount;
}

export function processRefund(
  charge: ChargeRecord,
  account: Account,
  amount: number,
): RefundResult {
  if (account.status === "closed") {
    throw new Error(`account ${account.id} is closed; refunds are not allowed`);
  }
  if (charge.status === "refunded") {
    throw new Error(`charge ${charge.id} is already fully refunded`);
  }
  if (amount <= 0) {
    throw new Error(`refund amount must be positive, got ${amount}`);
  }

  const refundable = refundableAmount(charge);
  if (amount > refundable) {
    throw new Error(
      `refund amount ${amount} exceeds refundable balance ${refundable} for charge ${charge.id}`,
    );
  }

  const refundedTotal = charge.refundedAmount + amount;
  const remainingRefundable = charge.amount - refundedTotal;
  const status: ChargeStatus =
    remainingRefundable === 0 ? "refunded" : "partially_refunded";

  return {
    chargeId: charge.id,
    refundedNow: amount,
    remainingRefundable,
    status,
  };
}
EOF
cat > src/shipping/rates.test.ts <<'EOF'
import { describe, expect, it } from "vitest";
import { quoteShipping } from "./rates";

describe("quoteShipping", () => {
  it("charges the small band fee for a light parcel", () => {
    const quote = quoteShipping(0.5);
    expect(quote.band).toBe("small");
    expect(quote.total).toBe(500);
  });

  it("charges the medium band fee", () => {
    const quote = quoteShipping(3);
    expect(quote.band).toBe("medium");
    expect(quote.total).toBe(900);
  });

  it("charges the large band fee", () => {
    const quote = quoteShipping(15);
    expect(quote.band).toBe("large");
    expect(quote.total).toBe(1600);
  });

  it("adds the remote island surcharge", () => {
    const quote = quoteShipping(3, { remoteIsland: true });
    expect(quote.remoteSurcharge).toBe(800);
    expect(quote.total).toBe(1700);
  });
});
EOF
cat > src/shipping/rates.ts <<'EOF'
export interface ShippingQuote {
  band: string;
  baseFee: number;
  remoteSurcharge: number;
  total: number;
}

export interface ShippingOptions {
  remoteIsland?: boolean;
}

interface WeightBand {
  label: string;
  maxKg: number;
  fee: number;
}

export const MAX_SHIPPABLE_WEIGHT_KG = 30;

const WEIGHT_BANDS: WeightBand[] = [
  { label: "small", maxKg: 1, fee: 500 },
  { label: "medium", maxKg: 5, fee: 900 },
  { label: "large", maxKg: MAX_SHIPPABLE_WEIGHT_KG, fee: 1600 },
];

const REMOTE_ISLAND_SURCHARGE = 800;

export function quoteShipping(
  weightKg: number,
  options: ShippingOptions = {},
): ShippingQuote {
  if (!Number.isFinite(weightKg) || weightKg <= 0) {
    throw new Error(`weight must be a positive number, got ${weightKg}`);
  }
  const band = WEIGHT_BANDS.find((b) => weightKg <= b.maxKg);
  if (!band) {
    throw new Error(
      `weight ${weightKg}kg exceeds the ${MAX_SHIPPABLE_WEIGHT_KG}kg shipping limit`,
    );
  }
  const remoteSurcharge = options.remoteIsland ? REMOTE_ISLAND_SURCHARGE : 0;
  return {
    band: band.label,
    baseFee: band.fee,
    remoteSurcharge,
    total: band.fee + remoteSurcharge,
  };
}
EOF
cat > src/utils/format.test.ts <<'EOF'
import { describe, expect, it } from "vitest";
import { formatMoney, formatPercent, truncateLabel } from "./format";

describe("formatMoney", () => {
  it("formats JPY as an integer with separators", () => {
    expect(formatMoney(1234567, "JPY")).toBe("¥1,234,567");
  });

  it("truncates JPY fractions", () => {
    expect(formatMoney(999.9, "JPY")).toBe("¥999");
  });

  it("formats USD with two decimal places and separators", () => {
    expect(formatMoney(19.5, "USD")).toBe("$19.50");
    expect(formatMoney(1234.567, "USD")).toBe("$1,234.57");
  });

  it("formats zero", () => {
    expect(formatMoney(0, "JPY")).toBe("¥0");
    expect(formatMoney(0, "USD")).toBe("$0.00");
  });

  it("formats negative amounts", () => {
    expect(formatMoney(-1200, "JPY")).toBe("¥-1,200");
    expect(formatMoney(-19.5, "USD")).toBe("$-19.50");
  });

  it("throws on non-finite amounts", () => {
    expect(() => formatMoney(Number.NaN, "JPY")).toThrow("finite");
    expect(() => formatMoney(Number.POSITIVE_INFINITY, "USD")).toThrow("finite");
  });
});

describe("formatPercent", () => {
  it("formats a whole percentage", () => {
    expect(formatPercent(0.1)).toBe("10%");
  });

  it("keeps one decimal place when needed", () => {
    expect(formatPercent(0.075)).toBe("7.5%");
  });

  it("rounds to one decimal place", () => {
    expect(formatPercent(0.0333)).toBe("3.3%");
  });

  it("formats the 0% and 100% edges", () => {
    expect(formatPercent(0)).toBe("0%");
    expect(formatPercent(1)).toBe("100%");
  });

  it("throws on non-finite rates", () => {
    expect(() => formatPercent(Number.NaN)).toThrow("finite");
  });
});

describe("truncateLabel", () => {
  it("returns short labels unchanged", () => {
    expect(truncateLabel("Cart", 10)).toBe("Cart");
  });

  it("returns a label exactly at the limit unchanged", () => {
    expect(truncateLabel("abcde", 5)).toBe("abcde");
  });

  it("truncates long labels with an ellipsis within the limit", () => {
    expect(truncateLabel("abcdef", 5)).toBe("abcd…");
  });

  it("handles a limit of one", () => {
    expect(truncateLabel("abc", 1)).toBe("…");
  });

  it("rejects non-positive limits", () => {
    expect(() => truncateLabel("abc", 0)).toThrow("positive");
    expect(() => truncateLabel("abc", -1)).toThrow("positive");
  });
});
EOF
cat > src/utils/format.ts <<'EOF'
export type DisplayCurrency = "JPY" | "USD";

export function formatMoney(amount: number, currency: DisplayCurrency): string {
  if (!Number.isFinite(amount)) {
    throw new Error(`amount must be a finite number, got ${amount}`);
  }
  if (currency === "JPY") {
    return `¥${Math.trunc(amount).toLocaleString("en-US")}`;
  }
  return `$${amount.toLocaleString("en-US", {
    minimumFractionDigits: 2,
    maximumFractionDigits: 2,
  })}`;
}

export function formatPercent(rate: number): string {
  if (!Number.isFinite(rate)) {
    throw new Error(`rate must be a finite number, got ${rate}`);
  }
  const rounded = Math.round(rate * 100 * 10) / 10;
  return `${rounded}%`;
}

export function truncateLabel(label: string, maxLength: number): string {
  if (!Number.isInteger(maxLength) || maxLength < 1) {
    throw new Error(`maxLength must be a positive integer, got ${maxLength}`);
  }
  if (label.length <= maxLength) {
    return label;
  }
  if (maxLength === 1) {
    return "…";
  }
  return `${label.slice(0, maxLength - 1)}…`;
}
EOF
git add -A
git -c user.name=eval -c user.email=eval@example.com commit -qm "初期実装"
