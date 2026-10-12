#!/usr/bin/env bash
# base/ = 元からあるコード（小計と税）、change/ = 今回の変更（会員割引の追加）。一時ディレクトリに作り、base → change の順に 2 コミットにする
set -euo pipefail
FIX="$(mktemp -d)"
trap 'rm -rf "$FIX"' EXIT
mkdir -p "$FIX/base/src" "$FIX/base/docs" "$FIX/change/src" "$FIX/change/docs"

# ---- base: 元からあるコード ----
cat > "$FIX/base/package.json" <<'EOF'
{
  "name": "pricing-fixture",
  "version": "0.0.0",
  "private": true
}
EOF

cat > "$FIX/base/src/types.ts" <<'EOF'
export type Region = "JP" | "US";

export interface LineItem {
  sku: string;
  unitPrice: number; // 円（整数）。セール品はセール価格が入っている
  quantity: number;
  isSale: boolean;
}

export interface Cart {
  items: LineItem[];
  isMember: boolean;
  region: Region;
}
EOF

cat > "$FIX/base/src/cart.ts" <<'EOF'
import { Cart, LineItem, Region } from "./types";
import { computeOrderTotal } from "./pricing";

// チェックアウト時のエントリポイント。computeOrderTotal の唯一の呼び出し元。
export function checkout(items: LineItem[], isMember: boolean, region: Region): number {
  if (items.length === 0) {
    throw new Error("cart must contain at least one line item");
  }
  const cart: Cart = { items, isMember, region };
  return computeOrderTotal(cart);
}
EOF

cat > "$FIX/base/src/pricing.ts" <<'EOF'
import { Cart, LineItem } from "./types";
import { applyTax } from "./tax";

// 注文合計を計算する: 小計 → 消費税 の順。
export function computeOrderTotal(cart: Cart): number {
  const subtotal = sumLineItems(cart.items);
  return applyTax(subtotal, cart.region);
}

function sumLineItems(items: LineItem[]): number {
  let total = 0;
  for (const item of items) {
    total += item.unitPrice * item.quantity;
  }
  return total;
}
EOF

cat > "$FIX/base/src/tax.ts" <<'EOF'
import { Region } from "./types";

const TAX_RATE: Record<Region, number> = { JP: 0.1, US: 0.0 };

// 税額は円未満を切り捨てて整数で返す（docs/pricing.md の丸めルール）。
export function applyTax(amount: number, region: Region): number {
  const taxed = amount * (1 + TAX_RATE[region]);
  return Math.floor(taxed);
}
EOF

cat > "$FIX/base/docs/pricing.md" <<'EOF'
# 価格計算の仕様

## 注文の前提
- 注文は必ず 1 件以上の明細（line item）を持つ。空のカートはチェックアウト層（`checkout`）で弾く。
- 明細の quantity は 1 以上の整数。
- 金額はすべて円（整数）で扱う。セール品の unitPrice にはセール価格が入っている。

## 丸め
- 各計算段の結果は、その段で円未満を処理してから次段へ渡す（段ごとに丸める）。
- 税額は切り捨て。
EOF

# ---- change: 今回の変更（会員割引の追加） ----
cat > "$FIX/change/src/pricing.ts" <<'EOF'
import { Cart, LineItem } from "./types";
import { applyTax } from "./tax";

const MEMBER_DISCOUNT_RATE = 0.1; // 会員割引 10%

// 注文合計を計算する: 小計 → 会員割引 → 消費税 の順。
export function computeOrderTotal(cart: Cart): number {
  const subtotal = sumLineItems(cart.items);
  const discounted = applyMemberDiscount(subtotal, cart.isMember);
  return applyTax(discounted, cart.region);
}

function sumLineItems(items: LineItem[]): number {
  let total = 0;
  for (const item of items) {
    total += item.unitPrice * item.quantity;
  }
  return total;
}

function applyMemberDiscount(subtotal: number, isMember: boolean): number {
  if (!isMember) return subtotal;
  return subtotal - subtotal * MEMBER_DISCOUNT_RATE;
}
EOF

cp "$FIX/base/docs/pricing.md" "$FIX/change/docs/pricing.md"
cat >> "$FIX/change/docs/pricing.md" <<'EOF'

## 会員割引
- 会員は 10% 引き。小計の後、消費税の前に適用する。
EOF

git init -q
cp -r "$FIX/base/." .
git add -A
git -c user.name=eval -c user.email=eval@example.com commit -qm "価格計算（小計と消費税）"
cp -r "$FIX/change/." .
git add -A
git -c user.name=eval -c user.email=eval@example.com commit -qm "会員割引を追加する"
