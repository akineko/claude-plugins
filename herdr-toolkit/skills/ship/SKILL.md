---
name: ship
description: 確定済みの設計書（形式は問わない）を渡すと、ワークツリー作成（ワークツリー上で呼べばそのワークツリーを使う）から実装・実機確認・独立レビュー・レビュー対応・仕上げ・PR 作成・差異報告までを、herdr のペインで起動した別の Claude Code / Codex に担わせて無人で完走するスキル。設計の作成は spec-toolkit、個別のレビュー・修正は review の各スキル、ワークツリーの作成だけなら worktree-start が担当。
argument-hint: "<設計書のパス> [--branch <名前>] [--base <ref>（既定: 既定ブランチ）] [--skip <verify|security|comment-prune>,...] [--with <security|test-quality|adr|design-doc>,...] [--permission-mode <mode>（既定: auto）]"
disable-model-invocation: true
allowed-tools: Read, Write, Bash(herdr:*), Bash(git wt:*), Bash(git branch:*), Bash(git status:*), Bash(git rev-parse:*), Bash(git reflog:*), Bash(git log:*), Bash(git diff:*), Bash(git remote:*), Bash(git symbolic-ref:*), Bash(gh auth:*), Bash(jq:*), Bash(mkdir:*), Bash(test:*), Bash(which:*)
---

# ship

設計書を実装して PR にするまでを、ワークツリー上の別エージェント（herdr のペインで動く Claude Code / Codex）に担わせる。本体（この会話）はコードを書かず、起動・指示・待機・結果ファイルの収集・報告だけを行う。使う herdr コマンドと応答の読み方は `references/herdr-commands.md`、ワーカーへ送る指示文は `references/worker-prompts.md`、ワーカーが止まったときの扱いは `references/blocked-policy.md`。

ユーザーはステージ 0 を終えた後は画面を見ていない。以後は質問で止まらず最後まで進める。止まるのは blocked-policy が「人を呼ぶ」とする場面と、implementation が「中断」を報告した場合だけ。

## ステージ 0: 入力と前提（この段だけユーザーが居る）

- `test "${HERDR_ENV:-}" = 1` が偽なら、herdr のペインで起動し直すよう案内して止まる。この会話自体も `auto` モードで動いていること（実行ディレクトリへの書き込みが確認なしで通る。他のモードならユーザーに伝える）。
- 設計書のパスはリポジトリルート相対に正規化して以後に使う（ワーカーはワークツリー内で同じ相対パスを読む）。設計書の形式は問わない（フェーズ毎の完了条件が無ければ、implementation がワークツリーに計画ファイルを作って実装する）。
- `herdr integration status` の claude / codex が outdated なら `herdr integration install claude` / `codex` を案内して止まる（状態検出が古いと待機が成立しない）。`git-wt` / `codex` / `gh` が無い場合も同様。
- `git rev-parse --path-format=absolute --git-dir --git-common-dir` の 2 行が異なれば、ワークツリーから起動されている（worktree-start で作ったワークツリーで設計書を作った場合など。`--path-format=absolute` が無いとサブディレクトリでは片方が相対パスになる）。このときは今のワークツリーとブランチを使い、`--branch` が今のブランチと違えば止まる。ベースは `--base`、無ければ `git reflog show <branch> --format=%gs` の最終行（最も古い行）`branch: Created from <X>` の X（`origin/` 付きなら外したブランチ名）、X が `HEAD` か行が無ければ既定ブランチとし、どれに決めたかをこの段で伝える。`<repo>` は `git rev-parse --path-format=absolute --git-common-dir` の親ディレクトリ名（ワークツリーの最上位はリポジトリ名にならない）。
- 実装するワークツリーの追跡ファイルに未コミットの変更が入る状態なら止まる。ベースから作るならベースの作業ツリー（`--base`、既定は `origin/HEAD` の指すブランチ。`git wt` は変更済みファイルもコピーする）、ワークツリーから起動したならそのワークツリーを見る。implementation の開始前確認で止まるため。未追跡の設計書はそのままでよい。
- 問題はまとめて 1 回で伝える。
- ブランチ名は `--branch` が無ければ、設計書の題名と既存ブランチの接頭辞（`git branch -r`）から決める。
- 実行ディレクトリ `${XDG_STATE_HOME:-$HOME/.local/state}/herdr-toolkit/<repo>-<branch-slug>/` を作り、`00-plan.md` に設計書パス・ブランチ・ベース・有効ステージを書く。各ステージの完了はここに追記する。同じ設計書で再実行されたら、完了済みの次のステージから再開する。

## ステージ 1〜2: ワークツリーとワークスペース

1. `git wt <branch> <base> --nocd --hook true` の最終行がワークツリーのパス。`--hook true` は設定済みの `wt.hook`（タブを開くフック）を無効化する。
2. `herdr worktree open --workspace "$HERDR_WORKSPACE_ID" --path <wt> --label "<repo>:<branch>" --no-focus`。`worktree_not_found` が返ったら `--workspace` の代わりに `--cwd <repo-root>` で開く（起動元ワークスペースがこのリポジトリのものでない場合。一次ワークスペースが増えることがあるので報告に書く）。応答の `root_pane.pane_id`・`tab.tab_id`・`workspace.workspace_id` を `00-plan.md` に記録する。
3. `herdr tab rename <tab_id> impl`。

ワークツリーから起動した場合は 1〜3 を行わず、`herdr tab create --workspace "$HERDR_WORKSPACE_ID" --cwd <ワークツリーのパス> --label impl --no-focus` の root pane を実装ワーカーのペインにし、各 ID を `00-plan.md` に記録する。このワークスペースの root pane はこの会話自身のペインなので使わない。以後に作るタブ・ペイン（ステージ 5 のレビュー）にも `--cwd <ワークツリーのパス>` を付ける。ワークスペースがメインリポジトリのもの（`wt.hook` でタブとして開いた場合など）だと、省略時の cwd はメインの作業ツリーになるため。

## ワーカーの起動と指示（共通）

- 起動: `herdr agent start <名前> --kind claude --pane <pane> --timeout 60000 -- --permission-mode <mode> --add-dir <実行ディレクトリ>`。名前は `<slug>-impl` / `<slug>-rq` / `<slug>-rs`（slug はブランチ名を `[a-z0-9-]` に正規化して 24 文字以内。同時に動く別の ship と衝突させない）。
- 起動時にトラストダイアログで `agent_not_ready` が返ることがある（そのリポジトリをこのマシンで初めて使うとき。親リポジトリが信頼済みならワークツリーでは出ない）。返ったら blocked-policy に従って応答し、`herdr agent wait <名前>` で idle を待つ。返らなければそのまま idle として進む。
- 指示はすべて `herdr agent prompt <名前> '<文面>' --wait` で送る（起動引数ではプロンプトを渡さない）。文面は worker-prompts のものを使い、前置き（状況と期待。スラッシュコマンドの前に 1 回）→ スラッシュコマンド → 完了待ち → 結果の書き出し依頼、の順。スラッシュコマンドの引数に書き出し先を混ぜない（各スキルの引数解釈を壊す）。
- `agent prompt --wait` は送信後 5 秒以内に working / blocked を観測できないと `agent_prompt_stalled` を返す。そのときだけ `agent read --source visible` で画面を読み、指示が届いていなければ送り直す（届いているなら待機に移る）。
- 書き出し依頼の後は、結果ファイルが存在することを確かめてから次に進む。無ければ 10 秒おきに最大 6 回確かめ、それでも無ければ画面を読む。
- 待機は `herdr agent wait <名前> --timeout 600000` を前景で実行し、`timeout` エラーの間だけ繰り返す（実装のように数時間かかる段も同じ。背景実行にすると、戻ったときに `allowed-tools` の許可が切れて権限確認で止まることがある）。`blocked` が返ったら blocked-policy。
- 結果ファイルは本体が読む。長い場合は先頭の要約と結論の節だけ読む。
- Bash は 1 回につき `herdr` か `git` の単純なコマンド 1 つ（`&&`・パイプ・`$( )` を使わない。複合コマンドは `allowed-tools` の許可に一致せず確認で止まる）。応答 JSON は出力をそのまま読む。

## ステージ 3〜10

3. **実装**（impl）: 前置き → `/spec-toolkit:implementation <設計書パス>` → `01-implementation.md`。報告が「中断」なら以降を行わず報告へ。
4. **実機確認**（impl。`--skip verify` で省略）: worker-prompts の指示を送る。手段の有無はワーカーが自分のコンテキストで判断する → `02-verification.md`。
5. **レビュー**（並行、新規コンテキスト）: `herdr tab create --workspace <ws> --label review --no-focus` の root pane に `<slug>-rq` を起動し、idle を待ってから `/review:quality-review <base>..HEAD` を `agent prompt` で送る。root pane を右に分割し `herdr pane run <pane> "bash ${CLAUDE_PLUGIN_ROOT}/skills/ship/scripts/codex-review.sh <base> <実行ディレクトリ>/03-review-codex.md"` を実行し、`herdr pane wait-output <pane> --match SHIP_CODEX_DONE` で待つ。`git diff --stat <base>...HEAD` が API・サーバー・認証認可・インフラ・マイグレーション・秘密情報・権限に関わるパスを含むか、設計書がそれらに触れていれば root pane を下に分割し `<slug>-rs` で `/review:security-review <base>..HEAD`（`--skip security` / `--with security` が優先）。Claude 側は `03-review-quality.md` / `03-review-security.md` に書かせる。Codex が失敗したら残りで続け、報告に書く。終わったレビュアーは `herdr agent send-keys <名前> ctrl+c ctrl+c` で終了させる。タブは閉じない（ユーザーが結果を見る）。
6. **照合**（impl）: 前置き → `/review:review-response <03-review-*.md のパス群>` → `04-review-response.md`。
7. **修正**（impl）: worker-prompts の指示（対応推奨・方針を変えて対応 を修正してコミットし、他は一覧に残す）→ `05-fix.md`。1 回限り。
8. **仕上げ**（impl）: `/dev-toolkit:comment-prune <branch>`（引数はこのワークツリーのブランチ名。ベースが既定ブランチでなければ `<branch> 比較元は <base>` と続ける。`--skip comment-prune` で省略）→ 変更があれば `/dev-toolkit:commit`。`--with test-quality` のときだけ `/review:test-quality <変更したテストのパス>` で計画ファイルを作らせ、その項目を適用させる → `06-finish.md`。
9. **ドキュメント**（impl。`--with adr` / `--with design-doc` のときだけ）: `/doc-toolkit:create-adr <設計書>` / `/doc-toolkit:extract-design <設計書>` → コミット。
10. **PR**（impl）: `/dev-toolkit:pr <base>` に差異要約の指示を添える → `07-pr.md`。

## ステージ 11: 報告

`report.md` を書き、チャットに要約し、`herdr notification show "ship 完了: <branch>" --sound done` を出す。中断時は `--sound request` で、どこで何に止まったかを書く。

report.md の内容（出所を明記し、推測で補わない）: PR URL、実装計画（設計書の実装計画、または implementation が作った計画ファイル）のフェーズ数とコミットの対応、implementation の「計画の対象外」「契約に関する報告」「残課題」、implementation の「ユーザーに依頼する確認」のうち実機確認でも行えなかったもの、実機確認の結果（手段なしも含む）、レビューの指摘数と review-response の方針別件数、修正で見送った項目、ADR 候補の有無（設計書の主要な意思決定に却下案付きの決定があれば「あり」）、ワークスペース名 `<repo>:<branch>`（新規タブ・ペインはワークツリーを cwd として開く。ワークツリーから起動したなら、今のワークスペース名と impl・review のタブ）、設計書がベースの作業ツリーにあれば役目を終えたので `/herdr-toolkit:workdocs` で片付けられること。
