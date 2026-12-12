#!/usr/bin/env bash
# doc-writing-* のケースで共有する入力を、カレントディレクトリに生成する。
# 題材: webhook の送信と再送（失敗したら指数バックオフで再送し、上限を超えたらデッドレターに移す）。
# 引数: adr（コード + ADR の置き場 + 設計書の下書き） | design（コード + standard 構成の docs/）
set -eu
mode="$1"

mkdir -p src/webhooks src/queue
cat > src/webhooks/deliverWebhook.ts <<'TS'
import { signPayload } from "./signPayload";
import { deadLetterQueue } from "../queue/deadLetterQueue";
import { webhookEvents } from "./webhookEvents";

const MAX_ATTEMPTS = 3;
const BASE_DELAY_MS = 2000;

export type WebhookJob = { url: string; eventType: string; body: unknown; attempt: number };

// キューのワーカーが、取り出したジョブごとに呼ぶ。
export async function deliverWebhook(job: WebhookJob, enqueue: (job: WebhookJob, delayMs: number) => void): Promise<void> {
  const payload = JSON.stringify(job.body);
  const res = await fetch(job.url, {
    method: "POST",
    headers: { "Content-Type": "application/json", "X-Signature": signPayload(payload) },
    body: payload,
  });
  if (res.ok) return;
  if (res.status < 500 || job.attempt + 1 >= MAX_ATTEMPTS) {
    await deadLetterQueue.push(job, res.status);
    webhookEvents.emit("deliveryFailed", { url: job.url, eventType: job.eventType, status: res.status });
    return;
  }
  enqueue({ ...job, attempt: job.attempt + 1 }, BASE_DELAY_MS * 2 ** job.attempt);
}
TS
cat > src/webhooks/signPayload.ts <<'TS'
import { createHmac } from "crypto";

// 受信側は、同じ秘密鍵で計算した署名と X-Signature を比べて改ざんを検出する。
export function signPayload(payload: string): string {
  const secret = process.env.WEBHOOK_SECRET ?? "";
  return createHmac("sha256", secret).update(payload).digest("hex");
}
TS
cat > src/webhooks/webhookEvents.ts <<'TS'
import { EventEmitter } from "events";

// deliveryFailed を受けた通知モジュールが、管理画面に失敗を表示する。
export const webhookEvents = new EventEmitter();
TS
cat > src/webhooks/eventTypes.ts <<'TS'
// 送信できるイベント種別。種別を足すときは、ここと送信元の両方を変える。
export const WEBHOOK_EVENT_TYPES = ["order.created", "order.shipped"] as const;
TS
cat > src/queue/deadLetterQueue.ts <<'TS'
// 再送をあきらめたジョブを保存する。運用者が原因を直してから手で再投入する。
export const deadLetterQueue = {
  async push(job: unknown, lastStatus: number): Promise<void> {
    void job;
    void lastStatus;
  },
};
TS

if [ "$mode" = "adr" ]; then
  mkdir -p docs/adr docs/plans
  cat > docs/adr/README.md <<'MD'
# Architecture Decision Records (ADR)

ファイル名は `NNNN-<ケバブケースのタイトル>.md`。新しい ADR は最大番号 + 1 で採番する。
MD
  cat > docs/adr/0001-job-queue.md <<'MD'
# 0001-job-queue

- Status: Accepted
- Date: 2026-09-01

## Context

時間のかかる処理を API のリクエストから切り離したい。

## Decision

非同期の処理はジョブキューのワーカーで実行する。
MD
  cat > docs/plans/webhook-retry-design.md <<'MD'
# webhook の再送 実装設計書（下書き）

ステータス: 下書き。レビュー前。

## 目的

送信先が一時的に落ちていても、webhook を取りこぼさない。

## 背景

- 送信先のサーバーが再起動するたびに、注文の webhook が届かなかったという問い合わせが月に数件ある。
- webhook の送信は、すべて `deliverWebhook` を通っている。

## 検討した案

### A. 呼び出し元で、その場で 3 回までやり直す

API のリクエストの中で同期的にやり直す。送信先が遅いと API の応答が数十秒止まるため採らない。

### B. キューに積み直し、指数バックオフで再送する。上限を超えたらデッドレターに移す

`deliverWebhook` が 5xx を受けたら、待ち時間を倍にしながらジョブをキューに積み直す。`MAX_ATTEMPTS` 回で届かなければ、ジョブを `deadLetterQueue` に移し、`deliveryFailed` を発行する。

### C. 外部の webhook 配信サービスに任せる

送信と再送を、外部の配信サービスに委ねる。

## 採用案: B

4xx は送信先の設定の誤りなので、再送せずにすぐデッドレターに移す。

## データモデル

変更なし。

## 実装フェーズ

### Phase 1: deadLetterQueue の追加（0.5 日）
### Phase 2: deliverWebhook の再送（1 日）
### Phase 3: deliveryFailed の管理画面への表示（0.5 日）

## テスト戦略

- `deliverWebhook.test.ts`: 503 → 再送 → 200 のケース、3 回とも 503 のケース、400 のケース
- `deadLetterQueue.test.ts`: push したジョブを取り出せる
MD
fi

if [ "$mode" = "design" ]; then
  mkdir -p docs/design docs/architecture docs/adr docs/guides
  cat > docs/README.md <<'MD'
# ドキュメント

## カテゴリ

- `adr/` — 意思決定の記録
- `design/` — 機能単位の設計（書き方は `design/README.md`）
- `architecture/` — 横断的な規約・方針（エラーハンドリング、ログなど）
- `guides/` — 開発の手順・ハウツー（書き方は `guides/README.md`）
MD
  cat > docs/design/README.md <<'MD'
# 機能設計ドキュメント

機能ごとの設計ドキュメントを置く。ファイル名は主題のケバブケース。
MD
  cat > docs/architecture/README.md <<'MD'
# アーキテクチャ方針

プロジェクト全体で守る規約・方針を置く。
MD
  cat > docs/adr/README.md <<'MD'
# Architecture Decision Records (ADR)
MD
  cat > docs/guides/README.md <<'MD'
# 開発ガイド

開発で繰り返し参照する手順・使い方を置く。ファイル名は作業や主題のケバブケース。
MD
fi
