#!/usr/bin/env python3
# setup-docs の eval の入力を生成する（evals/setup-docs-*/scaffold.sh から呼ぶ）
# 使い方: python3 setup-docs-fixtures.py <empty|conflict> <出力先>
import os
import sys
FILES = {
 "empty/README.md": "# todo-app\n\nHono で作る TODO API。チームで開発し、本番は Cloudflare Workers にデプロイしている。\n",
 "empty/package.json": "{ \"name\": \"todo-app\", \"version\": \"0.1.0\", \"scripts\": { \"test\": \"vitest\" }, \"dependencies\": { \"hono\": \"^4.0.0\" } }\n",
 "empty/CLAUDE.md": "# CLAUDE.md\n\nテストは `pnpm test`。\n",
 "empty/src/index.ts": "import { Hono } from \"hono\";\nconst app = new Hono();\napp.get(\"/todos\", (c) => c.json([]));\nexport default app;\n",
 "conflict/package.json": "{ \"name\": \"shop\", \"private\": true, \"scripts\": { \"test\": \"pnpm -r test\" } }\n",
 "conflict/pnpm-workspace.yaml": "packages:\n  - \"packages/*\"\n",
 "conflict/CLAUDE.md": "# CLAUDE.md\n\npnpm workspace のモノレポ。テストは `pnpm test`。\n",
 "conflict/docs/README.md": "# ドキュメント\n\n## 配置規約\n\n- `api/` — API の仕様（エンドポイント一覧）\n- `architecture/` — 横断的な方針\n- `features/` — 機能ごとの設計（`<機能名>-design.md`）\n- `libs/` — 利用ライブラリの使い方メモ\n- `plans/` — 実装計画。完了したら削除する\n- `research/` — 技術調査（`YYYY-MM-DD-<主題>.md`）\n- `specs/` — 実装仕様。実装後も仕様の正として残す\n- `archive/` — 古くなった文書の退避先\n",
 "conflict/docs/todo-later.md": "# 後でやること\n\n- 注文一覧の N+1 を直す（`packages/api/src/orders` の一覧取得で明細を1件ずつ読んでいる）\n",
 "conflict/docs/architecture/error-handling.md": "# エラーハンドリング\n\nAPI は例外を握りつぶさず、ドメインエラーは `AppError` に包んで返す。\n",
 "conflict/docs/plans/README.md": "# plans\n\n実装計画を置く。完了したら削除する。\n",
 "conflict/docs/libs/vitest.md": "# vitest の使い方\n\n- ワークスペースごとに `pnpm --filter @shop/api test` で回す\n- ハマりどころ: `vi.mock` はファイル先頭に巻き上げられるので、変数を参照できない\n",
 "conflict/docs/specs/README.md": "# specs\n\n実装仕様を置く。\n",
 "conflict/docs/security-audit/2026-09-30-report.md": "# セキュリティ監査レポート（2026-09-30）\n\n- high: 返金 API に認可の確認が無い\n",
 "conflict/docs/archive/2025-legacy-checkout.md": "# 旧チェックアウトの構成（2025 年）\n\n2025 年まで使っていた旧チェックアウトの構成メモ。\n",
 "conflict/docs/api/orders.md": "# 注文 API\n\n- `GET /orders` — 注文一覧\n- `POST /orders/:id/refund` — 返金を依頼する\n",
 "conflict/docs/features/coupon-design.md": "# クーポン機能の設計\n\n## 現状の問題\n\nキャンペーンのたびに価格を手で書き換えている。\n\n## 方針\n\n注文時にクーポンコードを適用できるようにする。割引は定額と定率の2種類を実装する。\n\n## 実装ステップ\n\n1. `packages/api/src/coupon/` にクーポンの検証を実装する\n2. 注文 API にクーポンコードの引数を足す\n",
 "conflict/docs/features/refund-design.md": "# 返金機能の設計\n\n## 現状の問題\n\n返金は管理画面から手作業で決済代行の画面を操作しており、部分返金ができない。\n\n## 方針\n\n`POST /orders/:id/refund` を追加し、部分返金を実装する。返金 API は決済代行の返金が完了した時点で `completed` を返す。\n\n## 実装ステップ\n\n1. `packages/api/src/payment/refund.ts` に `requestRefund` を実装する\n2. 管理画面に返金ボタンを追加する\n",
 "conflict/docs/research/2026-08-01-payment-gateway-comparison.md": "# 決済代行の比較（2026-08-01 時点）\n\n候補 A と B を手数料・返金 API の有無で比較した。返金 API があるのは A のみ。\n",
 "conflict/docs/agreements/2026-10-01-refund-webhook.md": "---\nstatus: done\n---\n# 合意書: 返金完了の webhook\n\n## 提案\n\n- 返金失敗時の再試行を検討したい\n",
 "conflict/docs/decisions/v2-changes.md": "# v2 の変更点\n\n- 注文一覧のページングをカーソル方式に変更\n- 返金 API を追加\n",
 "conflict/docs/decisions/order-db-migration.md": "# 注文 DB の移行\n\n## 手順\n\n1. 新テーブル `orders_v2` を作る\n2. 二重書き込みを 1 週間続ける\n3. 読み込みを `orders_v2` に切り替え、旧テーブルを削除する\n",
 "conflict/.claude/rules/docs.md": "---\npaths:\n  - \"docs/**/*.md\"\n---\n\n@docs/README.md\n",
 "conflict/packages/api/package.json": "{ \"name\": \"@shop/api\", \"version\": \"0.0.0\", \"scripts\": { \"test\": \"vitest\" } }\n",
 "conflict/packages/api/src/payment/refund.ts": "// 返金 API。部分返金に対応する。\nexport type RefundStatus = \"requested\" | \"completed\" | \"failed\";\n\nexport async function requestRefund(orderId: string, amount: number) {\n  // 決済代行へ返金を依頼し、受け付けた時点で requested を返す（完了は webhook で更新）\n  return { orderId, amount, status: \"requested\" as RefundStatus };\n}\n",
 "conflict/packages/web/package.json": "{ \"name\": \"@shop/web\", \"version\": \"0.0.0\" }\n",
 "conflict/packages/web/src/App.tsx": "export function App() { return <main>shop</main>; }\n"
}
name, out = sys.argv[1], sys.argv[2]
prefix = f"{name}/"
for rel, text in FILES.items():
    if not rel.startswith(prefix):
        continue
    p = os.path.join(out, rel[len(prefix):])
    os.makedirs(os.path.dirname(p) or ".", exist_ok=True)
    with open(p, "w") as f:
        f.write(text)
