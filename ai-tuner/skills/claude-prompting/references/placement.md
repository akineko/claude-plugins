# 指示の置き場所と種別チェック（Claude Code）

出典: https://code.claude.com/docs/en/memory 、同 `/context-window`、`/skills`、`/sub-agents`（確認日: 2026-10-06。記載中の最新版は v2.1.283）

方針: Claude が既に知っている一般論（CLAUDE.md の含める／含めない、200 行の目安、frontmatter の基本項目）は書かない。バージョン依存で変わった事実と、このスキル固有のチェックだけを置く。一般論が必要なら上記ページを参照する。

読むタイミング: SKILL.md §2 の判定 4 と、§3.3 / §3.4 の種別チェック。

## 1. 置き場所の決定

| 残す情報の性質 | 置き場所 |
|---|---|
| 毎セッション必要な事実・規約 | `CLAUDE.md`（チーム共有）、`CLAUDE.local.md`（個人。gitignore）、`~/.claude/CLAUDE.md`（全プロジェクト） |
| 特定のパス・言語でだけ必要 | `.claude/rules/<topic>.md` に `paths:`（glob）。該当ファイルを Read / Write / Edit したときにロード。`paths` 無しは CLAUDE.md と同じ常時ロード |
| 多段の手順、時々しか要らない知識 | スキル（起動時だけロード） |
| 特定の時点で必ず実行させたいこと | hook（指示は文脈、hook は決定論的に実行される） |
| 出力が多い作業、ツールを制限したい作業 | サブエージェント |

- `@path` import は整理には使えるが、起動時に全部ロードされるので文脈は減らない。分割先は `paths` 付き rules かスキル。
- 条件付きでロードされるもの（`paths` 付き rules、サブディレクトリの CLAUDE.md と `.claude/rules/`）は会話履歴に入るので、compaction で要約されて消え、該当ファイルを再び扱うまで戻らない。ルートの CLAUDE.md と `paths` 無しの rules はディスクから再注入される。長いタスクの途中でも外れては困る指示は、常時ロードの側に置く。
- サブディレクトリの CLAUDE.md のロード条件は、公式では「配下のファイルを読んだとき」とだけ書かれ、Write は挙がっていない（`paths` 付き rules は Write も明記）。新規ファイルの作成時に効かせたいディレクトリの規約は、`paths` 付き rules に置く。
- `/context` の Memory files でロードを確認できる。`/doctor` はコードから導出できる内容（ディレクトリ構成、依存一覧、アーキテクチャ概要）の削減案を出す（v2.1.206 以降）。
- auto memory は Claude が書く学習記録で、人が書くルールの置き場所ではない。

## 2. AGENTS.md（v2.1.277 で仕様変更）

- 作業ディレクトリ以上に `CLAUDE.md` / `CLAUDE.local.md` が無いときに限り `AGENTS.md` を直接読む（既定設定 `claude-md-or-agents-md`）。`CLAUDE.local.md` を置くだけで `AGENTS.md` は読まれなくなる。
- 両方読ませるなら `/config` の Project instructions を `claude-md-and-agents-md`。Bedrock など直接読めない環境では `CLAUDE.md` から `@AGENTS.md` で import。同じ内容を両方に書かない。

## 3. SKILL.md

- frontmatter: `description` が起動判定の材料（`when_to_use` と合わせて 1,536 文字で切り詰め。主要ユースケースを先頭に）。`paths:` で該当ファイル作業時のみ自動ロード。`model:` / `effort:` でそのターンだけ上書き。`context: fork` で別コンテキスト実行。`disable-model-invocation: true` で手動起動限定、`user-invocable: false` で背景知識のみ。
- lifecycle: ロード後は会話の最後まで残り、後のターンで再読はされない。タスク中ずっと効く指示として書く。auto-compaction 後は各スキル先頭 5,000 トークン、合計 25,000 トークンまで再添付されるので、大きいスキルは compaction 後に再起動が要ることがある。
- listing 予算は文脈の 1%。溢れると起動頻度の低いスキルから description が落とされる。
- **種別チェック**: description に「何を・いつ」と兄弟スキルとの棲み分けがある。本文に SKILL.md §5 の持ち越しパターンが無い。出力形式が示されている。

## 4. サブエージェント定義（.claude/agents/*.md）

- `model`: `sonnet` / `opus` / `haiku` / `fable` / モデル ID / `inherit`。省略時はメイン会話のモデル。解決順は、呼び出し時の指定、frontmatter、`CLAUDE_CODE_SUBAGENT_MODEL`、メイン会話（v2.1.251 で環境変数の優先度が frontmatter より下がった）。
- 本文はシステムプロンプト全体になり、Claude Code の既定システムプロンプト（並列化やモデル別の調整を含む）は入らない。CLAUDE.md 群（ユーザー・プロジェクト・ローカル・rules・AGENTS.md）は通常どおりロードされ（`omitClaudeMd: true` で外せる）、auto memory は載らない。
- 結果を読むメイン会話には CLAUDE.md があるので、大半のルールはサブエージェントに再掲しない。必要なルール（「`vendor/` は無視」など）だけ委譲時のプロンプトに書く。
- `skills:` で本文ごとプリロードできる。サブエージェントにさらに委譲させるなら、既定の委譲抑制指示も入らないので条件を書く。
- **種別チェック**: 役割は 1〜2 文。担当範囲と担当外。ツール制約は frontmatter で。出力形式（構造）。SKILL.md §5 の持ち越しパターンが無い。独立したツール呼び出しを 1 応答にまとめる 1 文（任意）。`model:` を固定するなら `behaviors.md` のそのモデルの記載で再点検。

## 5. 起動の計測

- プラグインのスキルは plugin eval の `tool_used: Skill` grader で起動率を計測できる（`claude plugin eval`）。description を変えるたびに回す。
