# ship が使う herdr コマンド早見表

検証した herdr バージョン: 0.9.1（server 0.9.1 / protocol 22、2026-10-02〜03）。herdr を更新したら `herdr --skill` の本文と `herdr <group>`（例: `herdr worktree`）の出力でこの表を照合する。コマンドが unknown option 等で失敗したら、推測で直さず `herdr <group>` を実行して現行構文を確認してから続ける。

応答は JSON。ID は応答から読む（予測しない）。エラーは stderr に JSON で出て終了コード 1、構文エラーは 2。

## 検証済みの事実

- `git wt <branch> <base> --nocd --hook true`: 最終行が新ワークツリーの絶対パス。`.env`（gitignore 対象）と未追跡ファイルがコピーされる（`wt.copyignored` / `wt.copyuntracked` が true の環境）。`--hook` フラグはグローバル・ローカル両方の `wt.hook` 設定を置き換える。既存ブランチを渡すと作成せず既存ワークツリーのパスを返す。
- `herdr worktree open --workspace <ws> --path <wt> --label <text> --no-focus`: 応答 `.result` に `already_open`、`workspace`（`.workspace_id` / `.label` / `.worktree.repo_root`）、`tab`（`.tab_id`）、`root_pane`（`.pane_id` / `.cwd`）、`worktree`（`.branch` / `.path`）。起動元ワークスペースの cwd がそのリポジトリでないと `worktree_not_found`。その場合は `--cwd <repo-root>` で開く（リポジトリの一次ワークスペースが無ければ一次ワークスペースも作られる）。既に開いていれば `already_open: true` で同じワークスペースを返す。
- `herdr agent start <name> --kind claude --pane <pane> --timeout 60000 -- <claude の引数>`: 検出して入力可能になると `.result.agent.agent_status` を返す。新しいディレクトリではトラストダイアログで `agent_not_ready`（`.error.code`）が返るが名前は使える。起動引数に `"/skill args"` を渡すと、トラストダイアログを `down enter` で通した後でも実行される。
- `herdr agent prompt <name> "<text>" --wait --timeout <ms>`: 貼り付けと Enter を 1 回の送信で行う。`"/skill args"` の形でスキルを起動できる。`--wait` は idle / done / blocked のいずれかで戻る。`blocked` のエージェントには送れず `agent_blocked`。
- `herdr agent wait <name> [--timeout <ms>]`: timeout なしは無期限。状態が合えば即時に戻る。`timeout` エラーのときは再度 wait してよい（入力が届いていないことを意味しない）。
- `herdr agent read <name> --source visible`: 現在の画面。blocked 中に読めるのはこれだけ（`recent*` に `--lines` を付けると `agent_not_idle`）。idle なら `--source recent-unwrapped --lines 200` で履歴を読める。
- `herdr agent send-keys <name> <key>...`: `down` / `up` / `enter` / `esc` / `ctrl+c` など。`ctrl+c ctrl+c` で Claude Code を終了できる。
- `herdr tab create --workspace <ws> --label <text> --no-focus`: 応答 `.result.tab.tab_id` と `.result.root_pane.pane_id`。cwd は省略するとワークスペースに従う（`terminal.new_cwd` 既定 `follow`）。
- `herdr tab rename <tab_id> <label>`。
- `herdr pane split <pane> --direction right|down --no-focus [--cwd <path>] [--ratio <0〜1>]`: 応答 `.result.pane.pane_id`。
- `herdr pane run <pane> "<command>"`: コマンドと Enter を送る。実行はそのペインのシェル。
- `herdr pane wait-output <pane> --match <text> [--timeout <ms>]`: 既に出ている出力にも一致する。応答 `.result.matched_line`。
- `herdr pane close <pane>` / `herdr workspace close <ws>`: 自分が作ったものだけ閉じる。
- `herdr notification show "<title>" [--body <text>] --sound done|request`。
- `herdr integration status`: 行ごとに `claude: current (v10) (<path>)` / `codex: outdated (v6 < v8) (<path>)` / `pi: not installed (<path>)` の形式。`current` 以外なら更新を案内する。
- `herdr agent prompt <name> '<text>'`: 文面は単一引用符で囲み、バッククォート・`$`・単一引用符を含めない（二重引用符内ではコマンド置換が走る）。

## 呼び出し元の文脈

- `HERDR_WORKSPACE_ID` / `HERDR_TAB_ID` / `HERDR_PANE_ID` が自分のペインを指す。
- `--no-focus` を常に付け、ユーザーの表示を奪わない。
- エージェント名は `[a-z][a-z0-9_-]{0,31}` で、生存中のエージェントの間で一意。
