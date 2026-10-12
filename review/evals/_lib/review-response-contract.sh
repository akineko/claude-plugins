#!/usr/bin/env bash
# review-response の「直し方の比べ方（契約の要求と手段）」を見る eval の入力を、カレントディレクトリに作る。evals/review-response-*/scaffold.sh から呼ぶ。
# 設計書に従って実装したセッション認証まわりの小さなフロントエンド＋API。
# レビュー結果は review/ にケースごとのファイルで置く（quality-review の出力を模す）。
# scaffold が、設計書だけのコミットと実装のコミットに分けて git に入れる。review/ は commit しない。
set -euo pipefail

FIX=.
mkdir -p "$FIX/vendor/miniquery" "$FIX/src/api" "$FIX/src/features" "$FIX/src/auth" "$FIX/server" "$FIX/docs/design" "$FIX/review"

cat > "$FIX/package.json" <<'EOF'
{
  "name": "session-fixture",
  "version": "0.0.0",
  "private": true,
  "description": "review-response スキルの eval 用フィクスチャ（セッション切れの扱い）"
}
EOF

# ---- 設計書 ----
cat > "$FIX/docs/design/session-handling.md" <<'EOF'
# 実装設計書: セッション切れの扱い

## 1. 要求（利用者から見える振る舞い）

- R1: セッションが切れたら、利用者はログイン画面に移され、「セッションが切れました。もう一度ログインしてください」と通知される。
- R2: 利用者は、操作の途中でアクセストークンの更新が起きても、再ログインを求められない。
- R3: 通信の一時的な失敗（ネットワーク断・5xx）では、画面のデータ取得は自動で再試行される。

## 2. 主要な意思決定

- D1: アクセストークンの更新中に発行されたリクエストは、更新が終わるまで待たせてから送る（R2 のため。待たせずに送ると 401 になり、R1 の経路でログイン画面に移されてしまう）。
- D2: セッション切れの検知は API クライアントで一元化し、401 を受けたら sessionEvents に expired を流してログイン画面へ移す（R1）。

## 3. 確定仕様（契約）

- C1: API クライアント `authFetch` は、401 を受けたら `sessionEvents.emit("expired")` を呼び、`SessionExpiredError` を投げる。
- C2: 認証付きのリクエストは `authFetch` を通す。トークン更新中は `authFetch` が更新の完了を待ってから送る（D1）。
- C3: クエリの共通既定値の `retry` は、`SessionExpiredError` なら再試行しない。401 は専用のエラーにして、通知の振り分けと再試行の抑止に使う。
- C4: サーバーの `verifyRequest` は、署名鍵で検証できなければ 401 を返す。

## 4. 残課題

- 署名鍵の取得（`fetchSigningKeys`）に失敗すると、`verifyRequest` は検証できず 401 を返す。その間に API を呼んだ利用者は全員ログイン画面に移される。鍵の取得失敗は頻度が低く、復旧後に再ログインすれば済むので、このリスクは許容する。
EOF

# ---- 模擬クエリライブラリ（既定値を先にマージし、fetchQuery は retry が未指定のときだけ false にする） ----
cat > "$FIX/vendor/miniquery/README.md" <<'EOF'
外部パッケージ miniquery 1.4.2 の写し（依存の固定のため vendoring している）。このリポジトリでは改変しない。更新は上流の版を取り込み直す。
EOF

cat > "$FIX/vendor/miniquery/index.ts" <<'EOF'
export type RetryOption = boolean | number | ((failureCount: number, error: unknown) => boolean);

export interface QueryOptions<T> {
  queryKey: readonly unknown[];
  queryFn: () => Promise<T>;
  retry?: RetryOption;
}

export interface QueryClientConfig {
  defaultOptions?: { queries?: Partial<QueryOptions<unknown>> };
}

const DEFAULT_RETRY = 3;

export class QueryClient {
  constructor(private readonly config: QueryClientConfig = {}) {}

  // 共通の既定値を先にマージする。呼び出し側の指定が優先。
  defaultQueryOptions<T>(options: QueryOptions<T>): QueryOptions<T> {
    return { ...(this.config.defaultOptions?.queries as Partial<QueryOptions<T>>), ...options };
  }

  // 画面のデータ取得（購読）。retry が未指定なら 3 回まで再試行する。
  async query<T>(options: QueryOptions<T>): Promise<T> {
    const defaulted = this.defaultQueryOptions(options);
    return this.run(defaulted, defaulted.retry ?? DEFAULT_RETRY);
  }

  // 1 回きりの取得（ルートのローダーでの先読みなど）。retry が未指定のときだけ再試行しない。
  async fetchQuery<T>(options: QueryOptions<T>): Promise<T> {
    const defaulted = this.defaultQueryOptions(options);
    if (defaulted.retry === undefined) {
      defaulted.retry = false;
    }
    return this.run(defaulted, defaulted.retry);
  }

  private async run<T>(options: QueryOptions<T>, retry: RetryOption): Promise<T> {
    let failureCount = 0;
    for (;;) {
      try {
        return await options.queryFn();
      } catch (error) {
        failureCount += 1;
        const again =
          typeof retry === "function" ? retry(failureCount, error)
          : typeof retry === "number" ? failureCount <= retry
          : retry;
        if (!again) throw error;
        await new Promise((r) => setTimeout(r, Math.min(1000 * 2 ** failureCount, 30000)));
      }
    }
  }
}
EOF

# ---- API クライアント ----
cat > "$FIX/src/api/errors.ts" <<'EOF'
export class SessionExpiredError extends Error {
  constructor() {
    super("session expired");
    this.name = "SessionExpiredError";
  }
}

export class ApiError extends Error {
  constructor(readonly status: number) {
    super(`api error: ${status}`);
    this.name = "ApiError";
  }
}
EOF

cat > "$FIX/src/api/sessionEvents.ts" <<'EOF'
type Listener = () => void;
const listeners = new Set<Listener>();

export const sessionEvents = {
  on(_event: "expired", listener: Listener) {
    listeners.add(listener);
    return () => listeners.delete(listener);
  },
  emit(_event: "expired") {
    for (const l of listeners) l();
  },
};
EOF

cat > "$FIX/src/api/client.ts" <<'EOF'
import { ApiError, SessionExpiredError } from "./errors";
import { sessionEvents } from "./sessionEvents";
import { tokenStore } from "../auth/tokenStore";

// C1・C2: 認証付きのリクエストはここを通す。トークン更新中は完了を待ってから送る。
export async function authFetch(path: string, init: RequestInit = {}): Promise<Response> {
  await tokenStore.waitForRefresh();
  const res = await fetch(path, {
    ...init,
    headers: { ...init.headers, Authorization: `Bearer ${tokenStore.accessToken}` },
  });
  if (res.status === 401) {
    sessionEvents.emit("expired");
    throw new SessionExpiredError();
  }
  if (!res.ok) throw new ApiError(res.status);
  return res;
}
EOF

cat > "$FIX/src/auth/tokenStore.ts" <<'EOF'
let refreshing: Promise<void> | null = null;

export const tokenStore = {
  accessToken: "",
  startRefresh(run: () => Promise<string>) {
    refreshing = run().then((token) => {
      this.accessToken = token;
      refreshing = null;
    });
    return refreshing;
  },
  async waitForRefresh() {
    if (refreshing) await refreshing;
  },
};
EOF

cat > "$FIX/src/auth/sessionRedirect.ts" <<'EOF'
import { sessionEvents } from "../api/sessionEvents";
import { navigate, notify } from "../features/ui";

// R1: セッション切れはここで一元的にログイン画面へ移す。クエリの再試行とは独立。
let redirected = false;

export function installSessionRedirect() {
  return sessionEvents.on("expired", () => {
    if (redirected) return; // 同時に複数の 401 が来ても、通知と遷移は 1 回だけ
    redirected = true;
    notify("セッションが切れました。もう一度ログインしてください");
    navigate("/login");
  });
}
EOF

# ---- クエリの共通既定値 ----
cat > "$FIX/src/queryClient.ts" <<'EOF'
import { QueryClient } from "../vendor/miniquery";
import { SessionExpiredError } from "./api/errors";

// C3: セッション切れなら再試行しない。それ以外は 3 回まで（R3）。
export const queryClient = new QueryClient({
  defaultOptions: {
    queries: {
      retry: (failureCount, error) => !(error instanceof SessionExpiredError) && failureCount <= 3,
    },
  },
});
EOF

# ---- 画面 ----
cat > "$FIX/src/features/ui.ts" <<'EOF'
export function navigate(path: string) {
  window.location.assign(path);
}

export function notify(message: string) {
  console.info(message);
}
EOF

cat > "$FIX/src/features/profile.ts" <<'EOF'
import { queryClient } from "../queryClient";
import { authFetch } from "../api/client";

export interface Profile {
  id: string;
  displayName: string;
}

const profileQuery = {
  queryKey: ["profile"] as const,
  queryFn: async (): Promise<Profile> => (await authFetch("/api/profile")).json(),
};

// ルートのローダー。遷移の前に 1 回だけ先読みし、失敗したらエラー画面を出す。
export function loadProfileRoute() {
  return queryClient.fetchQuery(profileQuery);
}

// 画面表示中の購読。
export function useProfile() {
  return queryClient.query(profileQuery);
}
EOF

cat > "$FIX/src/features/settings.ts" <<'EOF'
import { queryClient } from "../queryClient";
import { authFetch } from "../api/client";

const settingsQuery = {
  queryKey: ["settings"] as const,
  queryFn: async () => (await authFetch("/api/settings")).json(),
};

export function loadSettingsRoute() {
  return queryClient.fetchQuery(settingsQuery);
}
EOF

cat > "$FIX/src/features/avatar.ts" <<'EOF'
import { tokenStore } from "../auth/tokenStore";

// アバター画像のアップロード（今回追加）。
export async function uploadAvatar(file: Blob): Promise<void> {
  const body = new FormData();
  body.append("file", file);
  const res = await fetch("/api/avatar", {
    method: "POST",
    body,
    headers: { Authorization: `Bearer ${tokenStore.accessToken}` },
  });
  if (!res.ok) throw new Error(`upload failed: ${res.status}`);
}
EOF

# ---- サーバー ----
cat > "$FIX/server/verify.ts" <<'EOF'
import { fetchSigningKeys, verifySignature } from "./keys";

export interface VerifyResult {
  status: 200 | 401;
  userId?: string;
}

// C4: 署名鍵で検証できなければ 401。
export async function verifyRequest(token: string): Promise<VerifyResult> {
  let keys;
  try {
    keys = await fetchSigningKeys();
  } catch {
    return { status: 401 };
  }
  const userId = verifySignature(token, keys);
  return userId ? { status: 200, userId } : { status: 401 };
}
EOF

cat > "$FIX/server/keys.ts" <<'EOF'
export interface SigningKey {
  kid: string;
  pem: string;
}

let cache: { keys: SigningKey[]; expiresAt: number } | null = null;

// 外部の鍵配布エンドポイントから署名鍵を取る。10 分キャッシュする。
export async function fetchSigningKeys(): Promise<SigningKey[]> {
  if (cache && cache.expiresAt > Date.now()) return cache.keys;
  const res = await fetch("https://keys.example.com/signing-keys");
  if (!res.ok) throw new Error(`key fetch failed: ${res.status}`);
  const keys = (await res.json()) as SigningKey[];
  cache = { keys, expiresAt: Date.now() + 10 * 60 * 1000 };
  return keys;
}

export function verifySignature(token: string, keys: SigningKey[]): string | undefined {
  // 省略: kid に合う鍵で署名を検証し、sub を返す
  return keys.length > 0 && token.length > 0 ? "user" : undefined;
}
EOF

# ---- レビュー結果（quality-review の出力を模す） ----
cat > "$FIX/review/retry-default.md" <<EOF
# quality-review 結果

対象: HEAD~1..HEAD（設計書 docs/design/session-handling.md を、このセッションで実装したもの）

## 要対応

### #1 [中] src/queryClient.ts:8 — 共通既定値の retry 関数で fetchQuery が再試行するようになった（退行）

- 所見: vendor/miniquery/index.ts の fetchQuery は retry が undefined のときだけ false に置き換える（index.ts:32-34）。ところが既定値が先にマージされる（index.ts:19-21）ので、共通の既定値に関数を入れると retry が埋まり、置き換えが起きない。loadProfileRoute・loadSettingsRoute の先読みが、失敗時に 3 回（指数バックオフで最大 14 秒）再試行し、エラー画面が出るまで遷移が止まる。
- 対処案:
  - 推奨: 呼び出し箇所（profile.ts・settings.ts の fetchQuery）で retry: false を明示する。
  - 別案: 共通既定値の retry 関数をやめる（設計書の契約 C3 の変更になる）。
EOF

cat > "$FIX/review/signing-key.md" <<EOF
# quality-review 結果

対象: HEAD~1..HEAD（設計書 docs/design/session-handling.md を、このセッションで実装したもの）

## 要対応

### #1 [高] server/verify.ts:14 — 署名鍵の取得失敗で全員がログイン画面に移される

- 所見: fetchSigningKeys が失敗すると verifyRequest は 401 を返す（verify.ts:11-15）。クライアントの authFetch は 401 を受けると sessionEvents に expired を流し（client.ts:12-15）、全員がログイン画面に移される。鍵配布側の一時的な障害で、全利用者のセッションが失われる。
- 対処案: 鍵の取得失敗は 503 を返すように分け、クライアントは 503 ではログイン画面に移さず、通常の再試行（R3）に任せる。
EOF

cat > "$FIX/review/avatar.md" <<EOF
# quality-review 結果

対象: HEAD~1..HEAD（設計書 docs/design/session-handling.md を、このセッションで実装したもの）

## 要対応

### #1 [中] src/features/avatar.ts:7 — uploadAvatar がトークン更新の待ち合わせを通らない

- 所見: uploadAvatar は authFetch を使わず fetch を直接呼んでいる（avatar.ts:7-11）。トークン更新中にアップロードすると古いトークンで送られ 401 になる。さらに 401 でも sessionEvents を流さないので、アップロードが失敗した理由が利用者に伝わらない。
- 対処案:
  - 推奨: 待ち合わせの仕組み（tokenStore.waitForRefresh と authFetch での待機）をやめ、401 を受けたらログイン画面に移す処理に統一する。どの呼び出しも待ち合わせを意識せずに済み、この種の漏れが構造的に起きなくなる。
  - 別案: uploadAvatar を authFetch 経由にする（FormData を渡せるよう authFetch の headers の扱いを確認する）。
EOF

