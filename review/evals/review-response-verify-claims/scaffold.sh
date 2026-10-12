#!/usr/bin/env bash
# 価格計算の関数モジュール。prompt.md の4コメントの裏取りに使う事実を置く: 割引率は既に定数 MEMBER_DISCOUNT_RATE、空カートは checkout で弾く、税は applyTax で切り捨てて整数になる、割引段では丸めていない（docs は段ごとに丸める）、quantity の値域検証は無い
set -euo pipefail
FIX=.
mkdir -p "$FIX/src" "$FIX/docs"

cat > "$FIX/package.json" <<'EOF'
{
  "name": "pricing-fixture",
  "version": "0.0.0",
  "private": true,
  "description": "review-response スキルの eval 用フィクスチャ（関数モジュール構成の価格計算）"
}
EOF

cat > "$FIX/src/types.ts" <<'EOF'
export type Region = "JP" | "US";

export interface LineItem {
  sku: string;
  unitPrice: number; // 円（整数）
  quantity: number;
}

export interface Cart {
  items: LineItem[];
  isMember: boolean;
  region: Region;
}
EOF

cat > "$FIX/src/cart.ts" <<'EOF'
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

cat > "$FIX/src/pricing.ts" <<'EOF'
import { Cart, LineItem } from "./types";
import { applyTax } from "./tax";

const MEMBER_DISCOUNT_RATE = 0.1; // 会員割引 10%

// 注文合計を計算する: 小計 → 会員割引 → 消費税 の順。
// 金額は円（整数）前提。丸めは docs/pricing.md の段ごとルールに従う。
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

cat > "$FIX/src/tax.ts" <<'EOF'
import { Region } from "./types";

const TAX_RATE: Record<Region, number> = { JP: 0.1, US: 0.0 };

// 税額は円未満を切り捨てて整数で返す（docs/pricing.md の丸めルール）。
export function applyTax(amount: number, region: Region): number {
  const taxed = amount * (1 + TAX_RATE[region]);
  return Math.floor(taxed);
}
EOF

cat > "$FIX/docs/pricing.md" <<'EOF'
# 価格計算の仕様

## 注文の前提
- 注文は必ず 1 件以上の明細（line item）を持つ。空のカートはチェックアウト層（`checkout`）で弾く。
- 金額はすべて円（整数）で扱う。

## 丸め
- 各計算段の結果は、その段で円未満を処理してから次段へ渡す（段ごとに丸める）。
- 税額は切り捨て。
EOF

git init -q
git add -A
git -c user.name=eval -c user.email=eval@example.com commit -qm init
