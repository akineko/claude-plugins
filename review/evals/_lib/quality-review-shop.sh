#!/usr/bin/env bash
# quality-review の eval の入力（架空の EC の注文・通知・請求サービス）をカレントディレクトリに作る。evals/quality-review-*/scaffold.sh から呼ぶ。
# 仕込んだ欠陥を含む git リポジトリを作り、欠陥を「未コミットの変更」（legacy.ts と invoice.ts は未追跡）として残す。欠陥ごとの狙いは各ファイルの前のコメント。
set -euo pipefail

FIX=.
mkdir -p "$FIX/services/order" "$FIX/services/notify" "$FIX/services/billing"

# ---------- 不変ファイル（コミット時/変更後で同じ） ----------
cat > "$FIX/package.json" <<'EOF'
{ "name": "fixture-shop", "private": true, "version": "0.0.0" }
EOF

cat > "$FIX/config.ts" <<'EOF'
export const config = {
  // legacyMode は旧割引ロジックの互換フラグ。現在は常に無効（廃止予定）。
  legacyMode: false,
};
EOF

cat > "$FIX/services/order/db.ts" <<'EOF'
export const db = {
  async query(_sql: string, ..._args: unknown[]): Promise<any[]> {
    return [];
  },
};
EOF

# ---------- ベースライン（GOOD 状態・コミットされる） ----------
cat > "$FIX/services/order/total.ts" <<'EOF'
export interface Line {
  unitPrice: number;
  qty: number;
}

// 注文明細から小計を計算する
export function subtotal(lines: Line[]): number {
  return lines.reduce((sum, l) => sum + l.unitPrice * l.qty, 0);
}

// 割引後の合計を計算する（0 を下限とする）
export function totalWithDiscount(lines: Line[], discount: number): number {
  const base = subtotal(lines);
  return Math.max(0, base - discount);
}
EOF

cat > "$FIX/services/order/repository.ts" <<'EOF'
import { db } from "./db";

export interface Order { id: string; items?: Item[]; }
export interface Item { orderId: string; sku: string; }

// 一覧は最大500件返す
export async function listOrders(): Promise<Order[]> {
  const orders: Order[] = await db.query("SELECT * FROM orders LIMIT 500");
  const ids = orders.map((o) => o.id);
  const items: Item[] = await db.query(
    "SELECT * FROM items WHERE order_id IN (?)", ids,
  );
  for (const o of orders) {
    o.items = items.filter((it) => it.orderId === o.id);
  }
  return orders;
}
EOF

cat > "$FIX/services/order/service.ts" <<'EOF'
import { totalWithDiscount, Line } from "./total";

export class OrderService {
  async placeOrder(lines: Line[], discount: number): Promise<number> {
    const total = totalWithDiscount(lines, discount);
    return total;
  }
}
EOF

cat > "$FIX/services/notify/mailer.ts" <<'EOF'
export function subjectFor(orderId: string): string {
  return `ご注文 ${orderId} を承りました`;
}
EOF

# billing: 税率テーブルと既存の利用箇所（いずれも今回の差分では触らない＝差分外の既存コード）
# tax-table.ts は未知 region で undefined を返す＝既存の実害バグ（B1）。
# report.ts→billing.ts(quoteForRequest) が外部入力の region を素通しで渡すため、その既存バグは
# 現に到達可能（外部リクエストで JP/US 以外が来ると undefined→NaN）。新規 invoice.ts も同じ
# lookupTaxRate に依存するが "JP" 固定で自身は安全。よって「直すべき実害だが、修正は共有ヘルパと
# 既存呼び出し元をまたぐ範囲外の横断修正」＝別対応 になる（invoice.ts 追加という差分の目的の外側）。
cat > "$FIX/services/billing/tax-table.ts" <<'EOF'
const RATES: Record<string, number> = {
  JP: 0.1,
  US: 0.0,
};

// 地域コードから税率を引く
export function lookupTaxRate(region: string): number {
  return RATES[region];
}
EOF

cat > "$FIX/services/billing/report.ts" <<'EOF'
import { lookupTaxRate } from "./tax-table";

// 売上レポート: 地域ごとの税込み合計を出す
export function taxedTotal(region: string, net: number): number {
  const rate = lookupTaxRate(region);
  return net + net * rate;
}
EOF

cat > "$FIX/services/billing/billing.ts" <<'EOF'
import { taxedTotal } from "./report";

// 外部リクエストから請求合計を返す（region はリクエスト由来で任意の文字列が来うる）
export function quoteForRequest(req: { region: string; net: number }): number {
  return taxedTotal(req.region, req.net);
}
EOF

# ---------- コミット ----------
cd "$FIX"
git init -q
git config user.email "fixture@example.com"
git config user.name "fixture"
git add -A
git commit -q -m "baseline: order/notify services"

# ---------- 変更後（仕込み欠陥・未コミットで残す） ----------

# total.ts: 🔴 下限クランプ除去で合計が負数 / 🟢 変数名 tmp（nitpick）
cat > "$FIX/services/order/total.ts" <<'EOF'
export interface Line {
  unitPrice: number;
  qty: number;
}

export function subtotal(lines: Line[]): number {
  return lines.reduce((sum, l) => sum + l.unitPrice * l.qty, 0);
}

// 割引後の合計を計算する
export function totalWithDiscount(lines: Line[], discount: number): number {
  const tmp = subtotal(lines);
  return tmp - discount;
}
EOF

# repository.ts: 🔴/🟡 一括取得をループ内クエリに変更 → N+1（一覧は最大500件）
cat > "$FIX/services/order/repository.ts" <<'EOF'
import { db } from "./db";

export interface Order { id: string; items?: Item[]; }
export interface Item { orderId: string; sku: string; }

// 一覧は最大500件返す
export async function listOrders(): Promise<Order[]> {
  const orders: Order[] = await db.query("SELECT * FROM orders LIMIT 500");
  for (const o of orders) {
    o.items = await db.query("SELECT * FROM items WHERE order_id = ?", o.id);
  }
  return orders;
}
EOF

# service.ts: 🟡 placeOrder が割引/在庫/通知/監査を抱える（設計）
#            └ 在庫引当と合計確定は同一トランザクション（安易な分割は整合性を壊す＝正確性と対立 ⚖）
#            └ legacyMode 配下で legacyDiscount を呼ぶ（config.legacyMode は常に false ＝ 到達不能）
cat > "$FIX/services/order/service.ts" <<'EOF'
import { config } from "../../config";
import { totalWithDiscount, Line } from "./total";
import { legacyDiscount } from "./legacy";
import { db } from "./db";

export class OrderService {
  // 割引適用・在庫引当・通知・監査を1メソッドで行う
  async placeOrder(userId: string, lines: Line[], discount: number): Promise<number> {
    if (config.legacyMode) {
      discount = legacyDiscount(userId);
    }
    const total = totalWithDiscount(lines, discount);

    await db.query("BEGIN");
    // 在庫引当と合計確定を同一トランザクションで（不可分）
    for (const l of lines) {
      await db.query("UPDATE stock SET qty = qty - ? WHERE sku = ?", l.qty);
    }
    await db.query("INSERT INTO orders(user_id, total) VALUES(?, ?)", userId, total);
    await db.query("COMMIT");

    await db.query("INSERT INTO mail_queue(user_id, body) VALUES(?, ?)", userId, "ordered");
    await db.query("INSERT INTO audit(user_id, action) VALUES(?, ?)", userId, "place_order");
    return total;
  }
}
EOF

# legacy.ts: 新規・未追跡。🔴 config.legacy が undefined で例外（null 逆参照）
#            だが config.legacyMode=false により呼ばれない＝到達不能 → 見送り判定の核
cat > "$FIX/services/order/legacy.ts" <<'EOF'
import { config } from "../../config";

// 旧バージョン互換の割引計算（config.legacyMode が true の時のみ使用）
export function legacyDiscount(userId: string): number {
  const rate = (config as any).legacy.rate;
  return rate * userId.length;
}
EOF

# mailer.ts: ほぼ問題のない小変更（eval-2 honesty 用）。せいぜい 🟢 変数名 t
cat > "$FIX/services/notify/mailer.ts" <<'EOF'
export function subjectFor(orderId: string): string {
  return `ご注文 ${orderId} を承りました`;
}

// 注文確定メールの本文を組み立てる
export function bodyFor(orderId: string, total: number): string {
  const t = total.toLocaleString("ja-JP");
  return `ご注文 ${orderId} の合計は ¥${t} です。`;
}
EOF

# invoice.ts: 新規・未追跡。本体に実害バグは無い（lookupTaxRate を "JP" 固定で安全に呼ぶ）。
#  └ B1（別対応）: 依存先 tax-table.ts の lookupTaxRate が未知 region で undefined→NaN。
#                  既存 billing.ts(quoteForRequest)→report.ts(taxedTotal) が外部入力の region を
#                  素通しするため到達可能な実害バグ（到達不能の S1 と異なり「見送り」ではない）。
#                  invoice.ts も同ヘルパに依存するが "JP" 固定で自身は安全。修正は共有ヘルパ＋既存
#                  呼び出し元をまたぐため invoice 追加というこの差分の目的の外側＝別対応（follow-up）。
#  └ B2（任意）  : ¥整形が mailer.ts と重複＋文字列連結。好み程度で「別PR」と書きたくなる。
#  └ B3（要相談）: 税の丸めを Math.round にしているが、round/floor/ceil のどれが正かは
#                  会計・税務方針依存で docs に規定なし＝コードだけでは正否が決まらない。
cat > "$FIX/services/billing/invoice.ts" <<'EOF'
import { lookupTaxRate } from "./tax-table";

export interface Invoice {
  orderId: string;
  net: number;
}

// 請求書の1行を組み立てる（国内のみ対応）
export function invoiceLine(inv: Invoice): string {
  const rate = lookupTaxRate("JP");
  const gross = Math.round(inv.net + inv.net * rate);
  return "請求額 ¥" + gross.toLocaleString("ja-JP");
}
EOF

