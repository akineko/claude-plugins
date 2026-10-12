#!/usr/bin/env bash
# 注文・請求を含む shop-api に、部品・状態・失敗の分類・現状との差を多く含む設計書を置く（要点を絞れるかを見る複雑な題材）
set -euo pipefail
. "$(dirname "$0")/../_lib/shop-api.sh"
shop_api_base
shop_api_billing_auth
mkdir -p docs/plans
cat > docs/plans/order-payment-consistency.md <<'EOF'
# 注文と決済の整合性 — 理想の設計

## 目的

- 決済に失敗した注文が「受け付けた」のまま残らない
- 決済会社との通信が途中で切れても、二重に請求しない
- 決済の結果が分からない注文を、人手を介さずに確定させる

## 要件

1. 注文 API は決済の完了を待たずに 202 を返す
2. 同じ注文に対する請求は、再試行しても決済会社側で 1 回だけ成立する
3. 決済の失敗が確定した注文は自動で取り消し、顧客に通知する
4. 30 分たっても結果が分からない注文は、決済会社に照会して確定させる
5. どの状態からどの状態に移ったかを、すべて記録する

## 構成

- `OrderService`: 注文と、送信待ちのメッセージ（outbox）を 1 つのトランザクションで書く
- `outbox` テーブル: 決済の依頼を、注文の書き込みと同時に記録する
- `PaymentWorker`: outbox を 1 秒ごとに読み、決済会社に請求する
- `PaymentGateway`: 決済会社の API。請求には `Idempotency-Key: order-<id>` を付ける
- `WebhookHandler`: 決済会社からの非同期の結果通知（`charge.succeeded` / `charge.failed`）を受ける
- `ReconcileJob`: 5 分ごとに、`payment_pending` のまま 30 分たった注文を決済会社に照会する
- `NotificationService`: 取り消しと確定を顧客にメールで知らせる
- `order_events` テーブル: 状態遷移の記録

## 注文の状態

| 状態 | 意味 |
|---|---|
| `created` | 注文を記録した。決済の依頼は outbox にある |
| `payment_pending` | 決済会社に請求した。結果待ち |
| `paid` | 決済が成立した |
| `payment_failed` | 決済の失敗が確定した |
| `cancelled` | 取り消した（payment_failed から自動で、または顧客の操作で） |

遷移: `created → payment_pending → paid`、`payment_pending → payment_failed → cancelled`、`created → cancelled`（顧客の取り消し）。

## 失敗の分類

| 決済会社の応答 | 分類 | 扱い |
|---|---|---|
| 200 `succeeded` | 成立 | `paid` |
| 402 `card_declined` | 確定した失敗 | `payment_failed`。再試行しない |
| 402 `insufficient_funds` | 確定した失敗 | `payment_failed`。再試行しない |
| 409 `idempotency_conflict` | 既に請求済み | 決済会社に照会して結果に合わせる |
| 429 | 一時的 | 指数バックオフで再試行（最大 5 回） |
| 5xx・タイムアウト | 結果不明 | `payment_pending` のまま。Webhook か ReconcileJob で確定 |

## 再試行と冪等性

- `PaymentWorker` は outbox の行を `FOR UPDATE SKIP LOCKED` で取り、複数台で動かしても同じ行を同時に処理しない
- 再試行は 1, 2, 4, 8, 16 秒の間隔。5 回失敗したら outbox の行を `dead` にし、`ReconcileJob` に任せる
- Webhook は同じ通知が複数回届くので、`event_id` を記録して 2 回目以降を捨てる
- Webhook と ReconcileJob が同じ注文を同時に確定させないよう、状態の更新は `WHERE status = 'payment_pending'` の条件付きで行う

## 現状との差

- 注文 API は決済の完了を待って 201 を返している（`src/api/routes.ts`）
- 決済に失敗しても注文は残り、請求書が `failed` になるだけ（`src/billing/invoiceService.ts`）
- 請求に冪等キーを付けていない（`src/billing/paymentGateway.ts`）
- 決済会社との通信で例外が起きると、請求書が `pending` のまま残り、回収する仕組みがない
- Webhook を受ける口がない
- 状態遷移の記録がない
EOF
g add -A
g commit -q -m "docs: 注文と決済の整合性の設計を追加"
