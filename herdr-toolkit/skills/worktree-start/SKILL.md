---
name: worktree-start
description: ブランチのワークツリーを git wt で作り、herdr のワークスペースとして開くだけのスキル。ワークツリーの作成から PR までを無人で進めるのは ship が担当。
argument-hint: "<ブランチ名か作業の説明> [--base <ref>（既定: 既定ブランチ）]"
disable-model-invocation: true
allowed-tools: Bash(herdr:*), Bash(git wt:*), Bash(git branch:*), Bash(git rev-parse:*), Bash(git symbolic-ref:*), Bash(git status:*), Bash(git config --get:*)
---

# worktree-start

ブランチのワークツリーを作り、herdr のワークスペースとして開く。フォーカスは移さない。Bash は 1 回につき単純なコマンド 1 つで実行する（`;`・`&&`・パイプを含む複合コマンドは `allowed-tools` の許可に一致せず、確認で止まる）。

1. ブランチ名は引数をそのまま使う。作業の説明が渡されたら、既存ブランチ（`git branch -r`）の接頭辞に合わせて決める。ベースは `--base`、無ければ `origin/HEAD` の指すブランチの名前（`origin/` を付けない）。
2. `git wt <branch> <base> --nocd --hook true` の最終行がワークツリーのパス（ブランチが既にあれば作らずに既存のワークツリーのパスを返す）。`--hook true` は設定済みの `wt.hook`（今のワークスペースにタブを開くフック）を止める。`--base` に `origin/` 付きの ref が渡されたときだけ、新しいブランチがそれを upstream として追跡するので、`git branch --unset-upstream <branch>` で外す（push 先がベースのブランチになるのを防ぐ）。
3. `herdr worktree open --workspace <ws> --path <wt> --label "<repo>:<branch>" --no-focus`。`<ws>` は `herdr pane current` の `.result.pane.workspace_id` の値をそのまま書く（`$HERDR_WORKSPACE_ID` のように変数を展開するコマンドは、`auto` 以外のモードで確認が出る）。`<repo>` はメインの作業ツリーのディレクトリ名で、`git rev-parse --path-format=absolute --git-common-dir` の親から取る（ワークツリーの中から呼ばれても同じ名前になる）。`worktree_not_found` が返ったら、`--workspace` の代わりにその親ディレクトリを `--cwd` に渡して開く（起動元ワークスペースがこのリポジトリのものでない場合）。

報告には、ワークスペース名とワークツリーのパスを書く。ベースの作業ツリーの追跡ファイルに未コミットの変更があれば、それも書く（`wt.copymodified` が true ならワークツリーにもコピーされている）。
