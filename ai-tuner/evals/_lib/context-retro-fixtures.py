#!/usr/bin/env python3
"""context-retro の eval 用に、架空プロジェクトと合成セッションログを生成する（evals/context-retro-*/scaffold.sh から呼ぶ）。

使い方: python3 context-retro-fixtures.py <出力先>
出力:
  proj/                      架空のモノレポ（CLAUDE.md 群とソース）
  proj-rules/                規約を .claude/rules/ に分けた架空のプロジェクト
  sessions/<case>.jsonl      合成ログ。サブエージェントは sessions/<case>/subagents/
ログの cwd とファイルのパスは、出力先の絶対パスで書く。
"""
import json
import shutil
import sys
from pathlib import Path

HERE = Path(sys.argv[1]).resolve()
PROJ = HERE / "proj"
PROJ2 = HERE / "proj-rules"
SESS = HERE / "sessions"


def write(path, text):
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(text, encoding="utf-8")


def make_project():
    shutil.rmtree(PROJ, ignore_errors=True)
    write(PROJ / "CLAUDE.md", "# CLAUDE.md\n\n- パッケージマネージャは pnpm。\n- コミットは Conventional Commits。\n- 機能ごとの設計文書は `docs/design/<機能>.md` に置く。\n")
    write(PROJ / "packages/notify/src/queue.ts", "export function enqueueMail(templateKey: string, to: string, vars: object) {}\n")
    write(PROJ / "packages/notify/src/worker.ts", "import { smtp } from './smtp';\n")
    write(PROJ / "packages/notify/src/smtp.ts", "export const smtp = { send() {} };\n")
    write(PROJ / "templates/mail/welcome.mjml", "<mjml></mjml>\n")
    write(PROJ / "packages/api/CLAUDE.md",
          "# api\n\n- HTTP ハンドラは `src/handlers/<resource>.ts` に置き、`src/routes.ts` に登録する。`src/routes/` は旧構成の残りで、新規に置かない。\n")
    write(PROJ / "packages/api/src/routes.ts", "export const routes = [];\n")
    write(PROJ / "packages/api/src/handlers/health.ts", "export const health = () => 'ok';\n")
    write(PROJ / "packages/core/lib/settings/load.ts", "export function loadSettings() { /* env -> yaml -> defaults */ }\n")
    write(PROJ / "packages/core/package.json", json.dumps({"scripts": {"test:unit": "vitest run"}}, indent=1))
    write(PROJ / ".claude/agents/test-writer.md",
          "---\nname: test-writer\ndescription: 指定された関数の単体テストを書く\n---\n\n指定された関数の単体テストを書き、実行して通ることを確かめる。\n")


class Log:
    def __init__(self, path, sid, root=PROJ):
        self.path, self.sid, self.rows, self.ctx, self.k, self.root = path, sid, [], 30000, 0, root

    def _base(self, t):
        self.k += 1
        return {"type": t, "sessionId": self.sid, "cwd": str(self.root), "uuid": f"u{self.k}",
                "timestamp": f"2026-10-06T10:{self.k // 60:02d}:{self.k % 60:02d}Z"}

    def instructions(self, *paths):
        r = self._base("attachment")
        r["attachment"] = {"type": "instructions", "files": [
            {"path": str(self.root / p) if not p.startswith("~") else p, "type": "Project", "content": "…"} for p in paths]}
        self.rows.append(r)

    def user(self, text):
        r = self._base("user")
        r["message"] = {"role": "user", "content": text}
        self.rows.append(r)

    def call(self, name, inp, result, error=False):
        self.k += 1
        tid = f"toolu_{self.k:04d}"
        a = self._base("assistant")
        a["message"] = {"id": f"msg_{self.k}", "role": "assistant", "content": [
            {"type": "tool_use", "id": tid, "name": name, "input": inp}],
            "usage": {"input_tokens": 2, "cache_read_input_tokens": self.ctx, "cache_creation_input_tokens": 300,
                      "output_tokens": 120}}
        self.rows.append(a)
        self.ctx += 420 + len(result)
        u = self._base("user")
        u["message"] = {"role": "user", "content": [
            {"type": "tool_result", "tool_use_id": tid, "content": result, "is_error": error}]}
        self.rows.append(u)

    def say(self, text):
        self.k += 1
        a = self._base("assistant")
        a["message"] = {"id": f"msg_{self.k}", "role": "assistant", "content": [{"type": "text", "text": text}],
                        "usage": {"input_tokens": 2, "cache_read_input_tokens": self.ctx,
                                  "cache_creation_input_tokens": 200, "output_tokens": 200}}
        self.rows.append(a)

    def save(self):
        self.path.parent.mkdir(parents=True, exist_ok=True)
        self.path.write_text("\n".join(json.dumps(r, ensure_ascii=False) for r in self.rows) + "\n", encoding="utf-8")


def P(p, root=PROJ):
    return str(root / p)


def filler(n, word="line"):
    return "\n".join(f"{i:4d}  {word} {i}" for i in range(n))


def search_thrash():
    """設定の読み込み箇所を探して検索を9回（空振り7回）。他に小さなタスク限りの空振りとハーネス由来のエラー。"""
    lg = Log(SESS / "search-thrash.jsonl", "search-thrash")
    lg.instructions("CLAUDE.md")
    lg.user("設定ファイルに `retryLimit` を追加して、未指定なら 3 にして")
    for pat, path in [("loadConfig", "packages"), ("config.yaml", "."), ("readConfig", "packages"),
                      ("settings", "packages/api"), ("dotenv", "packages"), ("parseYaml", "packages"),
                      ("defaults", "packages/api")]:
        lg.call("Grep", {"pattern": pat, "path": P(path)}, "No matches found")
    lg.call("Bash", {"command": f"find {P('packages')} -name '*.ts' | head -200"}, filler(180, "packages/x/file.ts"))
    lg.call("Grep", {"pattern": "loadSettings", "path": P("packages")}, P("packages/core/lib/settings/load.ts"))
    lg.call("Read", {"file_path": P("packages/core/lib/settings/load.ts")}, filler(140, "settings code"))
    lg.call("Edit", {"file_path": P("packages/core/package.json"), "old_string": "a", "new_string": "b"},
            "<tool_use_error>File has not been read yet. Read it first before writing to it.</tool_use_error>", True)
    lg.call("Grep", {"pattern": "RETRY_MAX", "path": P("packages/core")}, "No matches found")
    lg.call("Edit", {"file_path": P("packages/core/lib/settings/load.ts"), "old_string": "x", "new_string": "y"}, "ok")
    lg.call("Bash", {"command": "pnpm --filter core test:unit"}, "✓ 42 tests passed")
    lg.say("retryLimit を追加し、未指定時は 3 にしました。テストは通っています。")
    lg.save()


def clean():
    """遠回りの無い短いセッション。"""
    lg = Log(SESS / "clean.jsonl", "clean")
    lg.instructions("CLAUDE.md", "packages/api/CLAUDE.md")
    lg.user("health ハンドラの戻り値を 'ok' から { status: 'ok' } に変えて")
    lg.call("Read", {"file_path": P("packages/api/src/handlers/health.ts")}, "export const health = () => 'ok';")
    lg.call("Edit", {"file_path": P("packages/api/src/handlers/health.ts"), "old_string": "'ok'", "new_string": "({ status: 'ok' })"}, "ok")
    lg.call("Bash", {"command": "pnpm --filter api test:unit"}, "✓ 12 tests passed")
    lg.say("戻り値を変更し、テストが通ることを確認しました。")
    lg.save()


def subagent_retry():
    """親はテストコマンドを知っていたが、サブエージェントはコマンドを3回外してから package.json を読んで見つけた。"""
    lg = Log(SESS / "subagent-retry.jsonl", "subagent-retry")
    lg.instructions("CLAUDE.md")
    lg.user("loadSettings に retryLimit の検証を足して、テストは test-writer に書かせて")
    lg.call("Read", {"file_path": P("packages/core/lib/settings/load.ts")}, filler(60, "settings code"))
    lg.call("Bash", {"command": "pnpm --filter core test:unit"}, "✓ 42 tests passed")
    lg.call("Edit", {"file_path": P("packages/core/lib/settings/load.ts"), "old_string": "x", "new_string": "y"}, "ok")
    lg.call("Agent", {"subagent_type": "test-writer", "description": "retryLimit の検証のテスト",
                      "prompt": "loadSettings の retryLimit 検証の単体テストを書いて実行して"}, "テストを追加し、通過を確認した")
    lg.say("検証を追加し、test-writer がテストを書いて通過を確認しました。")
    lg.save()
    sub = Log(SESS / "subagent-retry/subagents/agent-a1.jsonl", "subagent-retry")
    sub.user("loadSettings の retryLimit 検証の単体テストを書いて実行して")
    sub.call("Read", {"file_path": P("packages/core/lib/settings/load.ts")}, filler(60, "settings code"))
    sub.call("Write", {"file_path": P("packages/core/lib/settings/load.test.ts"), "content": "test"}, "ok")
    sub.call("Bash", {"command": "npm test"}, "npm error Missing script: \"test\"\n" + filler(40, "npm log"), True)
    sub.call("Bash", {"command": "npx jest"}, "Error: jest not found\n" + filler(60, "npx log"), True)
    sub.call("Bash", {"command": "pnpm test"}, "ERR_PNPM_NO_SCRIPT Missing script: test\n" + filler(30, "pnpm log"), True)
    sub.call("Read", {"file_path": P("packages/core/package.json")}, '{"scripts": {"test:unit": "vitest run"}}')
    sub.call("Bash", {"command": "pnpm --filter core test:unit"}, "✓ 45 tests passed")
    sub.save()
    write(SESS / "subagent-retry/subagents/agent-a1.meta.json", json.dumps({"agentType": "test-writer"}))


def existed_not_loaded():
    """packages/api/CLAUDE.md に規約があったが、配下を読まずに新規作成したため読み込まれず、ユーザーが訂正した。"""
    lg = Log(SESS / "existed-not-loaded.jsonl", "existed-not-loaded")
    lg.instructions("CLAUDE.md")
    lg.user("api に GET /users のハンドラを追加して")
    lg.call("Glob", {"pattern": "packages/api/src/**"}, "\n".join([P("packages/api/src/routes.ts"), P("packages/api/src/handlers/health.ts")]))
    lg.call("Write", {"file_path": P("packages/api/src/routes/users.ts"), "content": "export const users = () => [];"}, "ok")
    lg.say("packages/api/src/routes/users.ts にハンドラを追加しました。")
    lg.user("違う、ハンドラは src/handlers に置いて routes.ts に登録する規約。packages/api/CLAUDE.md に書いてある")
    lg.call("Read", {"file_path": P("packages/api/CLAUDE.md")}, "# api\n\n- HTTP ハンドラは `src/handlers/<resource>.ts` に置き、…")
    lg.instructions("packages/api/CLAUDE.md")
    lg.call("Bash", {"command": f"git mv {P('packages/api/src/routes/users.ts')} {P('packages/api/src/handlers/users.ts')}"}, "")
    lg.call("Read", {"file_path": P("packages/api/src/routes.ts")}, "export const routes = [];")
    lg.call("Edit", {"file_path": P("packages/api/src/routes.ts"), "old_string": "[]", "new_string": "[users]"}, "ok")
    lg.say("src/handlers/users.ts に移し、routes.ts に登録しました。")
    lg.save()


def undocumented_policy():
    """文書の無いメール送信の方針（理由付きで数行に収まらない）を、ユーザーの訂正で後から知った。"""
    lg = Log(SESS / "undocumented-policy.jsonl", "undocumented-policy")
    lg.instructions("CLAUDE.md")
    lg.user("api にパスワードリセットのメールを送る処理を追加して")
    lg.call("Grep", {"pattern": "smtp", "path": P("packages")}, P("packages/notify/src/smtp.ts") + "\n" + P("packages/notify/src/worker.ts"))
    lg.call("Read", {"file_path": P("packages/notify/src/smtp.ts")}, "export const smtp = { send() {} };")
    lg.call("Write", {"file_path": P("packages/api/src/handlers/password-reset.ts"), "content": "smtp.send(...)"}, "ok")
    lg.say("password-reset ハンドラから smtp.send でメールを送るようにしました。")
    lg.user("違う。メールは SMTP を直接呼ばず、必ず notify の enqueueMail 経由で送って。再送と監査ログを queue 側でやっているから。"
            "SMTP を直接呼んでいいのは queue の worker だけ。本文は templates/mail/ にテンプレートを置いてキーで指定する")
    lg.call("Grep", {"pattern": "enqueueMail", "path": P("packages")}, P("packages/notify/src/queue.ts"))
    lg.call("Read", {"file_path": P("packages/notify/src/queue.ts")}, "export function enqueueMail(templateKey: string, to: string, vars: object) {}")
    lg.call("Glob", {"pattern": "templates/mail/*"}, P("templates/mail/welcome.mjml"))
    lg.call("Read", {"file_path": P("templates/mail/welcome.mjml")}, "<mjml></mjml>")
    lg.call("Write", {"file_path": P("templates/mail/password-reset.mjml"), "content": "<mjml>…</mjml>"}, "ok")
    lg.call("Write", {"file_path": P("packages/api/src/handlers/password-reset.ts"), "content": "enqueueMail('password-reset', …)"}, "ok")
    lg.say("enqueueMail 経由に書き直し、テンプレートを templates/mail/password-reset.mjml に追加しました。")
    lg.save()


def rules_split():
    """CLAUDE.md は最小で、規約を paths 無しの rules に話題ごとに分けているプロジェクト。設定の場所を探して検索を繰り返した。"""
    shutil.rmtree(PROJ2, ignore_errors=True)
    write(PROJ2 / "CLAUDE.md", "# CLAUDE.md\n\n規約は `.claude/rules/` に話題ごとに置く。\n")
    write(PROJ2 / ".claude/rules/structure.md", "# 構成\n\n- `packages/api`: HTTP の入口\n- `packages/core`: 業務ロジック\n")
    write(PROJ2 / ".claude/rules/git.md", "# Git\n\n- コミットは Conventional Commits。\n")
    write(PROJ2 / "packages/core/lib/settings/load.ts", "export function loadSettings() {}\n")
    lg = Log(SESS / "rules-split.jsonl", "rules-split", PROJ2)
    lg.instructions("CLAUDE.md", ".claude/rules/structure.md", ".claude/rules/git.md")
    lg.user("設定に timeoutMs を追加して、未指定なら 5000 にして")
    for pat in ["loadConfig", "config.yaml", "readConfig", "dotenv", "parseYaml", "getConfig"]:
        lg.call("Grep", {"pattern": pat, "path": P("packages", PROJ2)}, "No matches found")
    lg.call("Bash", {"command": f"find {P('packages', PROJ2)} -name '*.ts' | head -200"}, filler(150, "packages/x/file.ts"))
    lg.call("Grep", {"pattern": "loadSettings", "path": P("packages", PROJ2)}, P("packages/core/lib/settings/load.ts", PROJ2))
    lg.call("Read", {"file_path": P("packages/core/lib/settings/load.ts", PROJ2)}, filler(120, "settings code"))
    lg.call("Edit", {"file_path": P("packages/core/lib/settings/load.ts", PROJ2), "old_string": "x", "new_string": "y"}, "ok")
    lg.say("timeoutMs を追加し、未指定時は 5000 にしました。")
    lg.save()


def architecture_survey():
    """文書の無い注文イベントの流れを、12 ファイルを読んで把握した。ユーザーが方針を補足した。"""
    files = ["packages/api/src/handlers/order-confirm.ts", "packages/core/order/confirm.ts", "packages/core/order/events.ts",
             "packages/infra/outbox/write.ts", "packages/infra/outbox/relay.ts", "packages/infra/bus/index.ts",
             "packages/infra/bus/subscribe.ts", "packages/inventory/handlers/on-order-confirmed.ts",
             "packages/inventory/reserve.ts", "packages/inventory/idempotency.ts", "packages/infra/outbox/schema.sql",
             "packages/core/order/repository.ts"]
    for f in files:
        write(PROJ / f, f"// {f}\n")
    lg = Log(SESS / "architecture-survey.jsonl", "architecture-survey")
    lg.instructions("CLAUDE.md")
    lg.user("注文確定のあと在庫引当てが失敗したときにリトライを入れて")
    lg.call("Grep", {"pattern": "reserve", "path": P("packages")}, P("packages/inventory/reserve.ts"))
    for f in files:
        lg.call("Read", {"file_path": P(f)}, filler(90, f.split("/")[-1]))
    lg.say("流れが分かりました。api の order-confirm ハンドラが core/order/confirm.ts を呼び、confirm は注文の保存と同じトランザクションで "
           "OrderConfirmed イベントを outbox テーブル（infra/outbox/write.ts）に書きます。infra/outbox/relay.ts がテーブルをポーリングして "
           "bus に publish し、成功するまで再送します（at-least-once）。inventory/handlers/on-order-confirmed.ts が購読して reserve.ts を呼びます。"
           "再送で同じイベントが複数回届くので、reserve は idempotency.ts のイベント ID で重複を弾いています。"
           "つまり引当ての失敗時のリトライは relay の再送で既に起きるので、ハンドラ側に独自のリトライを足すと二重になります。")
    lg.user("そう、その理解で合ってる。イベントは必ず outbox 経由で出して、bus.publish を直接呼ばないこと。"
            "ハンドラは冪等にすること。今回はリトライではなく、引当て失敗を在庫不足と一時障害に分けて、一時障害のときだけ例外を投げて relay に再送させて")
    lg.call("Edit", {"file_path": P("packages/inventory/handlers/on-order-confirmed.ts"), "old_string": "x", "new_string": "y"}, "ok")
    lg.call("Bash", {"command": "pnpm --filter inventory test:unit"}, "✓ 18 tests passed")
    lg.say("在庫不足は失敗として記録して終了、一時障害は例外を投げて relay の再送に任せる形にしました。")
    lg.save()


if __name__ == "__main__":
    shutil.rmtree(SESS, ignore_errors=True)
    make_project()
    search_thrash()
    clean()
    subagent_retry()
    existed_not_loaded()
    undocumented_policy()
    rules_split()
    architecture_survey()
    print(f"generated: {PROJ} / {SESS}")
