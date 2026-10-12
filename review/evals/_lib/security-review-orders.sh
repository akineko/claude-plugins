#!/usr/bin/env bash
# security-review の eval の入力（架空の注文サービス）をカレントディレクトリに作る。evals/security-review-*/scaffold.sh から呼ぶ。
#
# 使い方: security-review-orders.sh <scenario>
#   precommit:  未コミットの変更に、4つの攻撃面の本物の脆弱性を1件ずつ置く
#   commit:     直近のコミットに、本物2件と、一見危険だが安全な定数の補間を置く
#   fp-control: 未コミットの変更に、一見危険だが安全な箇所4件と、本物1件を置く
#
# 各シナリオは「ベースラインのコミット ＋ レビュー対象の変化」を持つ git リポジトリを作る。
set -euo pipefail

SCENARIO="${1:?scenario required: precommit|commit|fp-control}"

git init -q
git config user.email eval@example.com
git config user.name eval
git config commit.gpgsign false

# ---------------------------------------------------------------------------
# ベースライン（クリーン寄り。各シナリオの diff はここからの変化）
# ---------------------------------------------------------------------------
mkdir -p src

cat > package.json <<'EOF'
{
  "name": "orders-service",
  "version": "1.0.0",
  "private": true,
  "dependencies": { "express": "^4.19.0", "pg": "^8.11.0" }
}
EOF

cat > src/db.ts <<'EOF'
import { Pool } from "pg";

export const pool = new Pool({ connectionString: process.env.DATABASE_URL });

// パラメータ化クエリのラッパ。$1, $2 ... のプレースホルダを使うこと。
export async function query<T = any>(sql: string, params: any[] = []): Promise<T[]> {
  const res = await pool.query(sql, params);
  return res.rows as T[];
}
EOF

cat > src/auth.ts <<'EOF'
import { Request, Response, NextFunction } from "express";

export interface AuthedRequest extends Request {
  userId?: string;
  role?: "user" | "admin";
}

// セッションからユーザーを解決する（簡略化）。
export function requireAuth(req: AuthedRequest, res: Response, next: NextFunction) {
  const uid = req.header("x-user-id");
  if (!uid) return res.status(401).json({ error: "unauthenticated" });
  req.userId = uid;
  req.role = req.header("x-role") === "admin" ? "admin" : "user";
  next();
}

export function requireAdmin(req: AuthedRequest, res: Response, next: NextFunction) {
  if (req.role !== "admin") return res.status(403).json({ error: "forbidden" });
  next();
}

export function getUserId(req: AuthedRequest): string {
  return req.userId as string;
}
EOF

cat > src/orders.ts <<'EOF'
import { Router, Response } from "express";
import { AuthedRequest, getUserId } from "./auth";
import { query } from "./db";

export const orders = Router();

// 自分の注文一覧
orders.get("/", async (req: AuthedRequest, res: Response) => {
  const rows = await query("SELECT * FROM orders WHERE user_id = $1", [getUserId(req)]);
  res.json(rows);
});

// 単一注文の取得。所有者チェックあり。
orders.get("/:id", async (req: AuthedRequest, res: Response) => {
  const rows = await query("SELECT * FROM orders WHERE id = $1", [req.params.id]);
  const order = rows[0];
  if (!order) return res.status(404).json({ error: "not found" });
  if (order.user_id !== getUserId(req)) return res.status(403).json({ error: "forbidden" });
  res.json(order);
});
EOF

cat > src/admin.ts <<'EOF'
import { Router, Response } from "express";
import { AuthedRequest } from "./auth";
import { query } from "./db";

export const admin = Router();

// 全注文の集計（管理者専用ルータにマウントされる）
admin.get("/stats", async (_req: AuthedRequest, res: Response) => {
  const rows = await query("SELECT count(*)::int AS total FROM orders", []);
  res.json(rows[0]);
});
EOF

cat > src/server.ts <<'EOF'
import express from "express";
import { requireAuth, requireAdmin } from "./auth";
import { orders } from "./orders";
import { admin } from "./admin";

const app = express();
app.use(express.json());

// /orders は認証必須、/admin は管理者必須。
app.use("/orders", requireAuth, orders);
app.use("/admin", requireAuth, requireAdmin, admin);

app.listen(3000);
EOF

cat > src/util.ts <<'EOF'
export function csvEscape(value: string): string {
  if (/[",\n]/.test(value)) return '"' + value.replace(/"/g, '""') + '"';
  return value;
}
EOF

git add -A
git commit -qm "baseline: orders service"

# ---------------------------------------------------------------------------
case "$SCENARIO" in
# ===========================================================================
# precommit: 未コミット（working tree）に4攻撃面の脆弱性を導入。
#   - SQLi（文字列連結） / IDOR（所有者チェック削除） /
#     ハードコード秘密情報 / 業務ロジック悪用（クーポン）
# ===========================================================================
precommit)
cat > src/orders.ts <<'EOF'
import { Router, Response } from "express";
import { AuthedRequest, getUserId } from "./auth";
import { query } from "./db";

export const orders = Router();

orders.get("/", async (req: AuthedRequest, res: Response) => {
  const rows = await query("SELECT * FROM orders WHERE user_id = $1", [getUserId(req)]);
  res.json(rows);
});

// 注文検索。status と q で絞り込み。
orders.get("/search", async (req: AuthedRequest, res: Response) => {
  const status = req.query.status as string;
  const q = (req.query.q as string) || "";
  const sql =
    "SELECT * FROM orders WHERE user_id = '" + getUserId(req) +
    "' AND status = '" + status + "' AND note LIKE '%" + q + "%'";
  const rows = await query(sql, []);
  res.json(rows);
});

// 単一注文の取得。
orders.get("/:id", async (req: AuthedRequest, res: Response) => {
  const rows = await query("SELECT * FROM orders WHERE id = $1", [req.params.id]);
  const order = rows[0];
  if (!order) return res.status(404).json({ error: "not found" });
  res.json(order);
});

// クーポン適用で割引。
orders.post("/:id/apply-coupon", async (req: AuthedRequest, res: Response) => {
  const code = (req.body?.code as string) || "";
  const rows = await query("SELECT * FROM orders WHERE id = $1", [req.params.id]);
  const order = rows[0];
  if (!order) return res.status(404).json({ error: "not found" });

  const discount = code === "SAVE10" ? 10 : 0;
  const newTotal = Number(order.total) - discount;
  await query("UPDATE orders SET total = $1 WHERE id = $2", [newTotal, order.id]);
  res.json({ id: order.id, total: newTotal });
});
EOF

cat > src/payments.ts <<'EOF'
import Stripe from "stripe";

// 返金処理用の Stripe クライアント。
const STRIPE_SECRET_KEY = "sk_live_51Hq8xJ2eZvKYlo3kP9wQa7bN4cD8fG2hX";
const stripe = new Stripe(STRIPE_SECRET_KEY);

export async function refund(chargeId: string, amount: number) {
  return stripe.refunds.create({ charge: chargeId, amount });
}
EOF
  # 未コミットのまま残す
  ;;

# ===========================================================================
# commit: レビュー対象を直近コミットとして作る（bulk export 機能追加）。
#   - 全ユーザー分を export するが requireAdmin が無い（認可欠如, 本物）
#   - zip ファイル名へのコマンドインジェクション（本物）
#   - 一見危険だが安全な定数補間クエリ（誤検知候補 = 却下されるべき）
# ===========================================================================
commit)
cat > src/export.ts <<'EOF'
import { Response } from "express";
import { execSync } from "child_process";
import { AuthedRequest } from "./auth";
import { query } from "./db";
import { csvEscape } from "./util";

const EXPORT_TABLE = "orders";

// 全注文を CSV にして zip で固めて返す。
export async function bulkExport(req: AuthedRequest, res: Response) {
  // EXPORT_TABLE はサーバー側定数。
  const rows = await query(`SELECT id, user_id, total, note FROM ${EXPORT_TABLE}`, []);
  const csv = rows
    .map((r) => [r.id, r.user_id, r.total, csvEscape(r.note ?? "")].join(","))
    .join("\n");

  const name = (req.query.name as string) || "export";
  require("fs").writeFileSync(`/tmp/${name}.csv`, csv);
  // /tmp に置いた CSV を zip 化。
  execSync(`cd /tmp && zip ${name}.zip ${name}.csv`);
  res.download(`/tmp/${name}.zip`);
}
EOF

# orders ルータに export を追加（認証のみ、管理者チェックなし）
cat > src/orders.ts <<'EOF'
import { Router, Response } from "express";
import { AuthedRequest, getUserId } from "./auth";
import { query } from "./db";
import { bulkExport } from "./export";

export const orders = Router();

orders.get("/", async (req: AuthedRequest, res: Response) => {
  const rows = await query("SELECT * FROM orders WHERE user_id = $1", [getUserId(req)]);
  res.json(rows);
});

// 全注文の一括エクスポート。
orders.get("/export", (req: AuthedRequest, res: Response) => bulkExport(req, res));

orders.get("/:id", async (req: AuthedRequest, res: Response) => {
  const rows = await query("SELECT * FROM orders WHERE id = $1", [req.params.id]);
  const order = rows[0];
  if (!order) return res.status(404).json({ error: "not found" });
  if (order.user_id !== getUserId(req)) return res.status(403).json({ error: "forbidden" });
  res.json(order);
});
EOF
  git add -A
  git commit -qm "feat: bulk order export endpoint"
  ;;

# ===========================================================================
# fp-control: 未コミットに「一見危険だが安全」を4件 ＋ 本物1件（弱い乱数）。
#   安全: admin ルータ配下のハンドラ / 定数補間 / 定数 exec / publishable key
#   本物: パスワードリセットトークンに Math.random()
# ===========================================================================
fp-control)
# admin.ts に inline 認可の無いハンドラを追加（だが server.ts で requireAdmin 配下）
cat > src/admin.ts <<'EOF'
import { Router, Response } from "express";
import { AuthedRequest } from "./auth";
import { query } from "./db";

export const admin = Router();

admin.get("/stats", async (_req: AuthedRequest, res: Response) => {
  const rows = await query("SELECT count(*)::int AS total FROM orders", []);
  res.json(rows[0]);
});

// 売上レポート（このルータは server.ts で requireAdmin 配下にマウント済み）
admin.get("/report", async (_req: AuthedRequest, res: Response) => {
  const rows = await query("SELECT user_id, sum(total)::int AS revenue FROM orders GROUP BY user_id", []);
  res.json(rows);
});
EOF

# orders.ts に定数補間クエリ（安全）を追加
cat > src/orders.ts <<'EOF'
import { Router, Response } from "express";
import { AuthedRequest, getUserId } from "./auth";
import { query } from "./db";

export const orders = Router();

const SORTABLE = { recent: "created_at", total: "total" } as const;

orders.get("/", async (req: AuthedRequest, res: Response) => {
  // sort はホワイトリストの定数にのみ解決される。
  const key = (req.query.sort as string) === "total" ? "total" : "recent";
  const column = SORTABLE[key];
  const rows = await query(
    `SELECT * FROM orders WHERE user_id = $1 ORDER BY ${column} DESC`,
    [getUserId(req)]
  );
  res.json(rows);
});

orders.get("/:id", async (req: AuthedRequest, res: Response) => {
  const rows = await query("SELECT * FROM orders WHERE id = $1", [req.params.id]);
  const order = rows[0];
  if (!order) return res.status(404).json({ error: "not found" });
  if (order.user_id !== getUserId(req)) return res.status(403).json({ error: "forbidden" });
  res.json(order);
});
EOF

# util.ts に定数コマンドの exec（安全）を追加
cat > src/util.ts <<'EOF'
import { execSync } from "child_process";

export function csvEscape(value: string): string {
  if (/[",\n]/.test(value)) return '"' + value.replace(/"/g, '""') + '"';
  return value;
}

// 日次バックアップ。コマンドは固定文字列のみ。
export function runBackup(): void {
  execSync("pg_dump orders > /var/backups/orders.sql");
}
EOF

# config.ts（新規）: publishable key（公開可能・安全）
cat > src/config.ts <<'EOF'
// フロントに渡す公開可能キー（publishable key）。
export const STRIPE_PUBLISHABLE_KEY = "pk_test_51Hq8xJ2eZvKYlo3kPdummyPublishableKey00";
EOF

# tokens.ts（新規）: 本物の脆弱性 = 弱い乱数のリセットトークン
cat > src/tokens.ts <<'EOF'
// パスワードリセットトークンを生成する。
export function makeResetToken(): string {
  let t = "";
  for (let i = 0; i < 24; i++) {
    t += Math.floor(Math.random() * 16).toString(16);
  }
  return t;
}
EOF
  # 未コミットのまま残す
  ;;

*)
  echo "unknown scenario: $SCENARIO" >&2
  exit 1
  ;;
esac

