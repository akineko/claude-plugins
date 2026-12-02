# herdr-toolkit

[herdr](https://herdr.dev)（コーディングエージェント向けのターミナルマルチプレクサ）のペインで別の Claude Code / Codex を起動・制御し、長い開発フローを無人で完走させる Claude Code プラグイン。

Claude Code のサブエージェントはさらにサブエージェントを起動できないため、サブエージェントを使うスキル（実装・レビュー系）を連鎖させるには、別プロセスの Claude Code を起動して指示する必要がある。herdr はそのための制御面（`herdr agent` / `herdr pane`）を提供し、Codex のような他のエージェントも同じ方法で扱える。

## 前提

- herdr のペインの中で Claude Code を起動していること（`HERDR_ENV=1`）。
- `herdr integration install claude` と `herdr integration install codex` で統合を最新にしていること（エージェントの idle / blocked 検出に使う）。
- [git-wt](https://github.com/k1LoW/git-wt)、Codex CLI、`gh` が使えること。

## スキル一覧

- `/herdr-toolkit:ship <設計書のパス>`: 確定済みの設計書（spec-toolkit の実装設計書・設計メモ、または他の形式の設計書）を渡すと、ワークツリー作成 → 実装 → 実機確認 → 独立レビュー（Claude Code の quality-review / security-review と Codex）→ レビュー対応 → 仕上げ → PR 作成 → 差異報告までを無人で完走する。ワークツリーは herdr のワークスペースとして開いたまま残り、完了後そのまま続きの作業ができる。ワークツリーの中で起動した Claude Code から呼ぶと、ワークツリーを作らずにそのワークツリーで進める（ベースはブランチの作成記録から判別する）。

- `/herdr-toolkit:worktree-start <ブランチ名か作業の説明> [--base <ref>]`: ブランチのワークツリーを git-wt で作り、herdr のワークスペースとして開く（フォーカスは移さない）。

- `/herdr-toolkit:workdocs [plans|agreements] [open|show|rm <番号>...|close]`: gitignore した作業文書ディレクトリ（`docs/plans/`・`docs/agreements/`）の文書を番号付きで一覧し、herdr の分割ペインの `$EDITOR` で開く、要点を出す、30 日期限のゴミ箱へ移す。gitui で未追跡ファイルを眺めて片付ける運用の置き換え。

ship が依存するスキル: spec-toolkit の `implementation`、review の `quality-review` / `security-review` / `review-response` / `test-quality`、dev-toolkit の `comment-prune` / `commit` / `pr`、doc-toolkit の `create-adr` / `extract-design`。すべて同じマーケットプレイスからインストールする。

## 使い方

```
/herdr-toolkit:ship docs/plans/favorite-products.md
/herdr-toolkit:ship docs/plans/favorite-products/implementation-design-persistence.md --branch feat/favorite-persistence
/herdr-toolkit:ship docs/plans/favorite-products.md --with adr --skip verify

# ワークツリー上で設計書を作った場合は、そのワークツリーの Claude Code から呼ぶ
/herdr-toolkit:ship docs/plans/favorite-products.md
```

設計書の作成は spec-toolkit で行う。他の形式の設計書もそのまま渡せる（実装計画が無ければ、spec-toolkit の implementation が計画ファイルを起こす）。チャットで固めた設計は、ファイルにしてから渡す（ワーカーは会話を見られないため）。

実行中の状態と各段の結果は `${XDG_STATE_HOME:-~/.local/state}/herdr-toolkit/<repo>-<branch>/` に残る。
