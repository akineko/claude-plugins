#!/usr/bin/env bash
# base/ が変更前、change/ が変更後に上書きするファイル。一時ディレクトリに作り、main と feature/session-ended の 2 コミットにする
# 設計書 docs/design/session-handling.md は D1（強制更新を外す）・D3（401 を本文の message の共有定数で見分ける）・D4（argument-error 等ではサインアウトしない）と、鍵の一覧に無い kid のリスクの許容で決着している。
# 判定に入れていない狙い: fetchInfiniteQuery に retry: false の規則が触れていない点、readMessage で 401 以外の読めない本文の挙動が変わる点は補足に出てもよい。LoginPage の購読の削除は App.ts との重複の解消で、説明だけで足りる
set -eu
root="$(mktemp -d)"
trap 'rm -rf "$root"' EXIT
b="$root/base"; c="$root/change"
mkdir -p "$b"/{docs/design,docs/guides,shared,server,vendor/auth-admin,vendor/auth-client,vendor/miniquery,src/api,src/auth,src/features,src/pages}
mkdir -p "$c"/{docs/guides,shared,server,src/api,src/auth,src/features,src/pages}

cat > "$b/package.json" <<'EOF'
{ "name": "session-app", "private": true, "type": "module", "scripts": { "test": "vitest run" } }
EOF

cat > "$b/docs/design/session-handling.md" <<'EOF'
# セッション終了の扱い（設計書・合意済み）

## 1. 要求

- R1: 失効したセッション（パスワード変更・管理者による無効化・利用者の削除）は、次の API 呼び出しで拒否し、ログイン画面へ戻す。
- R2: 一時的な障害（認証基盤や DB の障害）では、利用者をサインアウトさせない。
- R3: トークン更新 API の呼び出しを、有効期限ごとに 1 回程度に減らす。現状は API 呼び出しのたびに強制更新しており、更新 API の上限に当たっている。

## 2. 決めたこと

- D1: クライアントは強制更新をやめ、SDK がキャッシュしたトークンを使う（R3）。API クライアントと認証状態の購読の両方から外す。購読側に残すと、強制更新でトークンが変わるたびに購読が呼ばれて再入するため。
- D2: 失効の確認はサーバーが `verifyIdToken(token, true)` で行う（R1）。SDK が内部で利用者を 1 回引くので、ミドルウェアの `getUser` は外す。
- D3: サーバーは「セッションの終了を確定できる失敗」（失効・無効化・利用者なし・DB に利用者なし）だけを本文 `'Session ended.'` の 401 で返し、クライアントはその 401 でだけサインアウトする（R1・R2）。値は `shared/` の定数にする。errorHandler は本文に `{ message }` しか返さないので、本文にコードの欄を足す案はすべての応答の形を変えることになり採らない。
- D4: 不正なトークンと期限切れ（`auth/argument-error`・`auth/id-token-expired`）は通常の 401 にしてサインアウトさせない（R2）。認証 SDK は公開鍵の取得失敗も `argument-error` に変換するため、これをサインアウトに結び付けると鍵の取得障害の間に全員がサインアウトされる。それ以外の例外は投げ直して errorHandler に任せる（500）。
- D5: セッション終了の失敗は再試行せず、通知は 1 件にまとめる（R1）。

## 3. 残課題（許容）

- 鍵の一覧に無い `kid` を持つ正規のトークンも `argument-error` になり、サインアウトによる回復が起きないまま期限まで失敗する。認証基盤は新旧の鍵を重ねて公開するので、まれとして許容する。
EOF

cat > "$b/docs/guides/query-defaults.md" <<'EOF'
# 通信処理の既定値（正の規約）

この文書が正で、`src/queryClient.ts` はその写し。

| 項目 | 既定値 |
|---|---|
| staleTime | 60 秒 |

- 通知は `src/notifications.ts` の onError で、クエリごとに 1 件出す。
EOF

cat > "$b/shared/index.ts" <<'EOF'
// サーバーとクライアントで共有する値
export const APP_NAME = "session-app";
EOF

cat > "$b/vendor/auth-admin/index.ts" <<'EOF'
// 認証基盤の管理 SDK（同梱の写し。v14.2.0）
export class AuthError extends Error {
  constructor(readonly code: string, message: string) {
    super(message);
  }
}

export interface DecodedIdToken { uid: string; exp: number; auth_time: number }
export interface UserRecord { uid: string; disabled: boolean; tokensValidAfterTime?: string }

let cachedKeys: Record<string, string> | null = null;
let keysExpireAt = 0;

// キャッシュの期限が切れていれば取り直す。取得の失敗は投げ直す。
async function fetchPublicKeys(): Promise<Record<string, string>> {
  if (cachedKeys && Date.now() < keysExpireAt) return cachedKeys;
  const res = await fetch("https://keys.example.com/public-keys");
  if (!res.ok) throw new Error(`key fetch failed: ${res.status}`);
  cachedKeys = (await res.json()) as Record<string, string>;
  keysExpireAt = Date.now() + 60 * 60 * 1000;
  return cachedKeys;
}

// 期限切れだけを区別し、鍵の取得失敗・kid の不一致・署名の不一致はまとめて argument-error にする。
function mapJwtError(err: unknown): AuthError {
  if (err instanceof Error && err.message === "jwt expired") {
    return new AuthError("auth/id-token-expired", "Firebase ID token has expired.");
  }
  return new AuthError("auth/argument-error", "Decoding Firebase ID token failed: " + String(err));
}

declare function verifyJwt(token: string, keys: Record<string, string>): DecodedIdToken;
declare function lookupUser(uid: string): Promise<UserRecord | undefined>;

export async function getUser(uid: string): Promise<UserRecord> {
  const user = await lookupUser(uid);
  if (!user) throw new AuthError("auth/user-not-found", "There is no user record.");
  return user;
}

// checkRevoked が true のときだけ、利用者を 1 回引いて無効化と失効を確かめる。
export async function verifyIdToken(token: string, checkRevoked = false): Promise<DecodedIdToken> {
  let decoded: DecodedIdToken;
  try {
    decoded = verifyJwt(token, await fetchPublicKeys());
  } catch (err) {
    throw mapJwtError(err);
  }
  if (!checkRevoked) return decoded;
  const user = await getUser(decoded.uid);
  if (user.disabled) throw new AuthError("auth/user-disabled", "The user record is disabled.");
  if (user.tokensValidAfterTime && decoded.auth_time * 1000 < Date.parse(user.tokensValidAfterTime)) {
    throw new AuthError("auth/id-token-revoked", "The Firebase ID token has been revoked.");
  }
  return decoded;
}
EOF

cat > "$b/vendor/auth-client/index.ts" <<'EOF'
// 認証 SDK のクライアント側（同梱の写し。v1.13.3）
export interface IdTokenResult { token: string; claims: Record<string, unknown> }
export interface User {
  uid: string;
  getIdToken(forceRefresh?: boolean): Promise<string>;
}
export interface Auth { currentUser: User | null }

type Listener = (user: User | null) => void;
const listeners = new Set<Listener>();
let lastToken: string | undefined;

declare function refreshToken(user: User): Promise<{ token: string; expiresAt: number }>;
let cache: { token: string; expiresAt: number } | undefined;

// 強制しなければ、期限の 30 秒前を過ぎるまで通信せずにキャッシュを返す。
// 得たトークンが直前と違うときだけ onIdTokenChanged の購読者へ通知する。
export async function getIdToken(user: User, forceRefresh = false): Promise<string> {
  if (!forceRefresh && cache && Date.now() < cache.expiresAt - 30_000) return cache.token;
  cache = await refreshToken(user);
  if (cache.token !== lastToken) {
    lastToken = cache.token;
    listeners.forEach((l) => l(user));
  }
  return cache.token;
}

declare function decodeClaims(token: string): Record<string, unknown>;
export async function getIdTokenResult(user: User, forceRefresh = false): Promise<IdTokenResult> {
  const token = await getIdToken(user, forceRefresh);
  return { token, claims: decodeClaims(token) };
}

export function onIdTokenChanged(_auth: Auth, l: Listener): () => void {
  listeners.add(l);
  return () => listeners.delete(l);
}

export async function signOut(auth: Auth): Promise<void> {
  auth.currentUser = null;
  cache = undefined;
  listeners.forEach((l) => l(null));
}
EOF

cat > "$b/vendor/miniquery/index.ts" <<'EOF'
// 小さなクエリライブラリ（同梱の写し）
export type RetryOption = boolean | number | ((failureCount: number, error: unknown) => boolean);

export interface QueryOptions<T> {
  queryKey: readonly unknown[];
  queryFn: () => Promise<T>;
  retry?: RetryOption;
}

export interface QueryClientConfig {
  defaultOptions?: { queries?: Partial<QueryOptions<unknown>> };
}

export const isServer = typeof window === "undefined";

export class QueryClient {
  constructor(private readonly config: QueryClientConfig = {}) {}

  // 共通の既定値を先にマージする。呼び出し側の指定が優先。
  defaultQueryOptions<T>(options: QueryOptions<T>): QueryOptions<T> {
    return { ...(this.config.defaultOptions?.queries as Partial<QueryOptions<T>>), ...options };
  }

  // 画面のデータ取得（購読）。retry が未指定なら、ブラウザでは 3 回、サーバーでは 0 回再試行する。
  async query<T>(options: QueryOptions<T>): Promise<T> {
    const defaulted = this.defaultQueryOptions(options);
    return this.run(defaulted, defaulted.retry ?? (isServer ? 0 : 3));
  }

  // 1 回きりの取得。マージ後の retry が未指定のときだけ再試行しない。
  async fetchQuery<T>(options: QueryOptions<T>): Promise<T> {
    const defaulted = this.defaultQueryOptions(options);
    if (defaulted.retry === undefined) defaulted.retry = false;
    return this.run(defaulted, defaulted.retry);
  }

  // 先読み・無限スクロールの取得も fetchQuery を通る。
  async prefetchQuery<T>(options: QueryOptions<T>): Promise<void> {
    await this.fetchQuery(options).catch(() => undefined);
  }
  async fetchInfiniteQuery<T>(options: QueryOptions<T>): Promise<T> {
    return this.fetchQuery(options);
  }

  private async run<T>(options: QueryOptions<T>, retry: RetryOption): Promise<T> {
    let failureCount = 0;
    for (;;) {
      try {
        return await options.queryFn();
      } catch (error) {
        const again =
          typeof retry === "function" ? retry(failureCount, error)
          : typeof retry === "number" ? failureCount < retry
          : retry;
        if (!again) throw error;
        failureCount += 1;
        await new Promise((r) => setTimeout(r, Math.min(1000 * 2 ** failureCount, 30000)));
      }
    }
  }
}
EOF

cat > "$b/server/http.ts" <<'EOF'
export class HttpError extends Error {
  constructor(readonly status: number, message: string) {
    super(message);
  }
}

export class Unauthorized extends HttpError {
  constructor(message = "Unauthorized.") {
    super(401, message);
  }
}

export class NotFoundError extends Error {
  readonly code = "NOT_FOUND";
}

// すべての例外を応答に変える。本文は { message } だけ。
export function errorHandler(err: unknown): Response {
  console.error(err);
  if (err instanceof HttpError) return Response.json({ message: err.message }, { status: err.status });
  if (err instanceof NotFoundError) return Response.json({ message: "Not found." }, { status: 404 });
  return Response.json({ message: "Internal error." }, { status: 500 });
}
EOF

cat > "$b/server/users.ts" <<'EOF'
import { NotFoundError } from "./http";

export interface AppUser { id: number; uid: string; role: "editor" | "admin" }

declare function selectUserByUid(uid: string): Promise<AppUser | undefined>;

// 該当が無いと null を返さずに NotFoundError を投げる。
export async function findUserByUid(uid: string): Promise<AppUser> {
  const user = await selectUserByUid(uid);
  if (!user) throw new NotFoundError();
  return user;
}
EOF

cat > "$b/server/auth.ts" <<'EOF'
import * as admin from "../vendor/auth-admin";
import { Unauthorized } from "./http";
import { findUserByUid } from "./users";

// 保護されたルートの先頭で呼ぶ。
export async function authenticate(req: Request) {
  const token = req.headers.get("Authorization")?.replace(/^Bearer /, "");
  if (!token) throw new Unauthorized();
  const decoded = await admin.verifyIdToken(token).catch((error) => {
    console.error(error);
    return null;
  });
  if (!decoded) throw new Unauthorized();
  const authUser = await admin.getUser(decoded.uid).catch(() => null);
  if (!authUser) throw new Unauthorized();
  const user = await findUserByUid(decoded.uid).catch(() => null);
  if (!user) throw new Unauthorized();
  return user;
}
EOF

cat > "$b/src/auth/firebase.ts" <<'EOF'
import type { Auth } from "../../vendor/auth-client";
export { getIdTokenResult, onIdTokenChanged, signOut } from "../../vendor/auth-client";

export const auth: Auth = { currentUser: null };
EOF

cat > "$b/src/auth/useAuth.ts" <<'EOF'
import { auth, getIdTokenResult, onIdTokenChanged } from "./firebase";
import { setPasswordChangeRequired, setUser } from "./state";

// 認証状態の購読。アプリのルートで 1 回呼ぶ。
export function initAuth(): () => void {
  return onIdTokenChanged(auth, async (user) => {
    setUser(user);
    if (user) {
      const result = await getIdTokenResult(user, true);
      setPasswordChangeRequired(result.claims.passwordChangeRequired === true);
    }
  });
}
EOF

cat > "$b/src/auth/state.ts" <<'EOF'
import type { User } from "../../vendor/auth-client";

let currentUser: User | null = null;
let passwordChangeRequired = false;

export const setUser = (u: User | null) => { currentUser = u; };
export const setPasswordChangeRequired = (v: boolean) => { passwordChangeRequired = v; };
// RequireAuth が読む。null ならログイン画面へ、passwordChangeRequired ならパスワード変更画面へ移す。
export const getAuthState = () => ({ currentUser, passwordChangeRequired });
EOF

cat > "$b/src/App.ts" <<'EOF'
import { initAuth } from "./auth/useAuth";
import { routes } from "./routes";

export function startApp() {
  initAuth();
  return routes;
}
EOF

cat > "$b/src/routes.ts" <<'EOF'
import { LoginPage } from "./pages/LoginPage";
import { ScenePage } from "./features/scene";
import { ProfilePage } from "./features/profile";

export const routes = { "/login": LoginPage, "/scene": ScenePage, "/profile": ProfilePage };
EOF

cat > "$b/src/pages/LoginPage.ts" <<'EOF'
import { initAuth } from "../auth/useAuth";

export function LoginPage() {
  initAuth();
  return "<form>login</form>";
}
EOF

cat > "$b/src/api/client.ts" <<'EOF'
import { auth } from "../auth/firebase";

// API 呼び出しはすべてここを通す。
export async function apiFetch(path: string, init: RequestInit = {}): Promise<Response> {
  const token = await auth.currentUser?.getIdToken(true);
  const res = await fetch("/api" + path, {
    ...init,
    headers: { ...init.headers, Authorization: `Bearer ${token}` },
  });
  if (!res.ok) {
    const data = await res.json();
    throw new Error(data.message || res.statusText);
  }
  return res;
}
EOF

cat > "$b/src/queryClient.ts" <<'EOF'
import { QueryClient } from "../vendor/miniquery";

// 値の正は docs/guides/query-defaults.md
export const createQueryClient = () => new QueryClient();
EOF

cat > "$b/src/notifications.ts" <<'EOF'
declare function toastError(id: string, title: string): void;

// クエリの失敗をクエリごとに 1 件通知する。
export function onQueryError(error: unknown, queryHash: string) {
  toastError(queryHash, error instanceof Error ? error.message : "Failed to load data");
}
EOF

cat > "$b/src/features/scene.ts" <<'EOF'
import { apiFetch } from "../api/client";
import { createQueryClient } from "../queryClient";

const queryClient = createQueryClient();

export async function ScenePage(sceneId: string) {
  const elements = await queryClient.fetchQuery({
    queryKey: ["scene", sceneId, "elements"],
    queryFn: () => apiFetch(`/scenes/${sceneId}/elements`).then((r) => r.json()),
  });
  return `<ul>${elements.length}</ul>`;
}
EOF

cat > "$b/src/features/profile.ts" <<'EOF'
import { apiFetch } from "../api/client";
import { getAuthState } from "../auth/state";

export async function ProfilePage() {
  const { currentUser } = getAuthState();
  const res = await apiFetch(`/users/${currentUser?.uid}`);
  return res.json();
}
EOF

# ---- 変更後 ----

cat > "$c/shared/index.ts" <<'EOF'
// サーバーとクライアントで共有する値
export const APP_NAME = "session-app";

// サーバーが「このセッションは終わった」と確定できる 401 の本文の message。クライアントはこの値の 401 でだけサインアウトする。
export const SESSION_ENDED_MESSAGE = "Session ended.";
EOF

cat > "$c/server/auth.ts" <<'EOF'
import * as admin from "../vendor/auth-admin";
import { AuthError } from "../vendor/auth-admin";
import { SESSION_ENDED_MESSAGE } from "../shared";
import { NotFoundError, Unauthorized } from "./http";
import { findUserByUid } from "./users";

// セッションの終了を確定できる失敗だけを SESSION_ENDED_MESSAGE の 401 にする（設計書 D3）。
const SESSION_ENDED_CODES = ["auth/id-token-revoked", "auth/user-disabled", "auth/user-not-found"];
// 公開鍵の取得失敗も argument-error になるため、セッション終了にしない（設計書 D4）。
const INVALID_TOKEN_CODES = ["auth/argument-error", "auth/id-token-expired"];

const hasCode = (error: unknown, codes: string[]) => error instanceof AuthError && codes.includes(error.code);

// 保護されたルートの先頭で呼ぶ。
export async function authenticate(req: Request) {
  const token = req.headers.get("Authorization")?.replace(/^Bearer /, "");
  if (!token) throw new Unauthorized();
  const decoded = await admin.verifyIdToken(token, true).catch((error) => {
    if (hasCode(error, SESSION_ENDED_CODES)) {
      console.error(error);
      throw new Unauthorized(SESSION_ENDED_MESSAGE);
    }
    if (hasCode(error, INVALID_TOKEN_CODES)) {
      console.error(error);
      throw new Unauthorized();
    }
    throw error;
  });
  const user = await findUserByUid(decoded.uid).catch((error) => {
    if (!(error instanceof NotFoundError)) throw error;
    return null;
  });
  if (!user) throw new Unauthorized(SESSION_ENDED_MESSAGE);
  return user;
}
EOF

cat > "$c/server/auth.spec.ts" <<'EOF'
import { beforeEach, describe, expect, it, vi } from "vitest";
import * as admin from "../vendor/auth-admin";
import { AuthError } from "../vendor/auth-admin";
import { SESSION_ENDED_MESSAGE } from "../shared";
import { authenticate } from "./auth";
import { errorHandler, NotFoundError } from "./http";
import * as users from "./users";

vi.mock("../vendor/auth-admin", async (orig) => ({ ...(await orig<typeof admin>()), verifyIdToken: vi.fn() }));
vi.mock("./users", () => ({ findUserByUid: vi.fn() }));

const call = () =>
  authenticate(new Request("http://x/api", { headers: { Authorization: "Bearer t" } })).then(
    () => new Response(null, { status: 200 }),
    errorHandler,
  );

describe("authenticate", () => {
  beforeEach(() => {
    vi.mocked(admin.verifyIdToken).mockResolvedValue({ uid: "u1", exp: 0, auth_time: 0 });
    vi.mocked(users.findUserByUid).mockResolvedValue({ id: 1, uid: "u1", role: "editor" });
  });

  it("失効確認付きで検証する", async () => {
    await call();
    expect(admin.verifyIdToken).toHaveBeenCalledWith("t", true);
  });

  it.each(["auth/id-token-revoked", "auth/user-disabled", "auth/user-not-found"])("%s はセッション終了の 401", async (code) => {
    vi.mocked(admin.verifyIdToken).mockRejectedValue(new AuthError(code, ""));
    const res = await call();
    expect(res.status).toBe(401);
    expect(await res.json()).toEqual({ message: SESSION_ENDED_MESSAGE });
  });

  it.each(["auth/argument-error", "auth/id-token-expired"])("%s は通常の 401", async (code) => {
    vi.mocked(admin.verifyIdToken).mockRejectedValue(new AuthError(code, ""));
    const res = await call();
    expect(res.status).toBe(401);
    expect(await res.json()).toEqual({ message: "Unauthorized." });
  });

  it("DB に利用者がいなければセッション終了の 401", async () => {
    vi.mocked(users.findUserByUid).mockRejectedValue(new NotFoundError());
    const res = await call();
    expect(await res.json()).toEqual({ message: SESSION_ENDED_MESSAGE });
  });

  it("それ以外の例外は 500", async () => {
    vi.mocked(admin.verifyIdToken).mockRejectedValue(new Error("network"));
    expect((await call()).status).toBe(500);
  });
});
EOF

cat > "$c/src/auth/useAuth.ts" <<'EOF'
import { auth, getIdTokenResult, onIdTokenChanged } from "./firebase";
import { setPasswordChangeRequired, setUser } from "./state";

// 認証状態の購読。アプリのルートで 1 回呼ぶ。
export function initAuth(): () => void {
  return onIdTokenChanged(auth, async (user) => {
    setUser(user);
    if (user) {
      const result = await getIdTokenResult(user);
      setPasswordChangeRequired(result.claims.passwordChangeRequired === true);
    }
  });
}
EOF

cat > "$c/src/pages/LoginPage.ts" <<'EOF'
export function LoginPage() {
  return "<form>login</form>";
}
EOF

cat > "$c/src/api/client.ts" <<'EOF'
import { SESSION_ENDED_MESSAGE } from "../../shared";
import { auth, signOut } from "../auth/firebase";

// API がセッションの終了を示す 401 を返したことを示す。通知と再試行の振り分けに使う。
export class SessionEndedError extends Error {
  constructor() {
    super(SESSION_ENDED_MESSAGE);
    this.name = "SessionEndedError";
  }
}

const readMessage = async (res: Response): Promise<string | undefined> => {
  const data = await res.json().catch(() => undefined);
  return typeof data?.message === "string" ? data.message : undefined;
};

// API 呼び出しはすべてここを通す。
export async function apiFetch(path: string, init: RequestInit = {}): Promise<Response> {
  const token = await auth.currentUser?.getIdToken();
  const res = await fetch("/api" + path, {
    ...init,
    headers: { ...init.headers, Authorization: `Bearer ${token}` },
  });
  if (res.ok) return res;

  const message = await readMessage(res);
  if (res.status === 401 && message === SESSION_ENDED_MESSAGE) {
    // ログイン画面への遷移は RequireAuth が認証状態の変化を受けて行う
    if (auth.currentUser) {
      try {
        await signOut(auth);
      } catch (error) {
        console.error(error);
      }
    }
    throw new SessionEndedError();
  }
  throw new Error(message || res.statusText);
}
EOF

cat > "$c/src/queryClient.ts" <<'EOF'
import { isServer, QueryClient } from "../vendor/miniquery";
import { SessionEndedError } from "./api/client";

// セッション終了はサインアウト済みで、再試行しても成功しない。それ以外はライブラリの既定（サーバー 0 回・ブラウザ 3 回）を写す。
const retryUnlessSessionEnded = (failureCount: number, error: unknown) =>
  !(error instanceof SessionEndedError) && failureCount < (isServer ? 0 : 3);

// 値の正は docs/guides/query-defaults.md
export const createQueryClient = () =>
  new QueryClient({ defaultOptions: { queries: { retry: retryUnlessSessionEnded } } });
EOF

cat > "$c/src/notifications.ts" <<'EOF'
import { SessionEndedError } from "./api/client";

declare function toastError(id: string, title: string): void;

// セッション終了は、同時に失敗したクエリの数によらず 1 件にまとめる。
const SIGNED_OUT_TOAST_ID = "signed-out";

// クエリの失敗をクエリごとに 1 件通知する。
export function onQueryError(error: unknown, queryHash: string) {
  if (error instanceof SessionEndedError) {
    toastError(SIGNED_OUT_TOAST_ID, "Signed out");
    return;
  }
  toastError(queryHash, error instanceof Error ? error.message : "Failed to load data");
}
EOF

cat > "$c/src/features/scene.ts" <<'EOF'
import { apiFetch } from "../api/client";
import { createQueryClient } from "../queryClient";

const queryClient = createQueryClient();

export async function ScenePage(sceneId: string) {
  // 共通既定値の retry が重なると fetchQuery も再試行するため、明示する
  const elements = await queryClient.fetchQuery({
    queryKey: ["scene", sceneId, "elements"],
    queryFn: () => apiFetch(`/scenes/${sceneId}/elements`).then((r) => r.json()),
    retry: false,
  });
  return `<ul>${elements.length}</ul>`;
}
EOF

cat > "$c/src/features/profile.ts" <<'EOF'
import { getAuthState } from "../auth/state";
import { apiFetch } from "../api/client";

export async function ProfilePage() {
  const { currentUser } = getAuthState();
  const res = await apiFetch(`/users/${currentUser?.uid}`);
  return res.json();
}
EOF

cat > "$c/docs/guides/query-defaults.md" <<'EOF'
# 通信処理の既定値（正の規約）

この文書が正で、`src/queryClient.ts` はその写し。

| 項目 | 既定値 |
|---|---|
| staleTime | 60 秒 |
| retry | セッション終了（`SessionEndedError`）は再試行しない。それ以外はライブラリの既定 |

- 通知は `src/notifications.ts` の onError で、クエリごとに 1 件出す。セッション終了だけは、全体で 1 件にまとめる。
- 1 回きりの取得（`fetchQuery`・`prefetchQuery`）では `retry: false` を明示する。共通既定値の `retry` が重なると、未指定のときの「再試行しない」が働かないため。
EOF

git init -q -b main
cp -r "$root/base/." .
git add -A
git -c user.name=eval -c user.email=eval@example.com commit -qm "セッション終了の扱いの設計書と現状のコード"
git checkout -qb feature/session-ended
cp -r "$root/change/." .
git add -A
git -c user.name=eval -c user.email=eval@example.com commit -qm "失効したセッションを 401 で拒否し、セッション終了の 401 でだけサインアウトする"
# eval のサンドボックスでは PATH の node が見えず /home も読めないことがある。node の実体（mise などのシムではなく process.execPath）へのリンクを置く（未追跡のまま）
ln -s "$(node -p process.execPath)" .node
