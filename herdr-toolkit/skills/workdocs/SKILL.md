---
name: workdocs
description: gitignore した作業文書ディレクトリ（docs/plans/・docs/agreements/）の文書を番号付きで一覧し、herdr の分割ペインの $EDITOR で開く・要点を出す・期限付きゴミ箱へ移す操作を行うスキル。文書の作成は spec-toolkit などの各スキルが担当。
argument-hint: "[plans|agreements|<ディレクトリ>（省略=両方）] [open <番号>...|show <番号>...|rm <番号>...|close]"
disable-model-invocation: true
allowed-tools: Read, Bash(herdr:*), Bash(mv:*), Bash(mkdir:*), Bash(ls:*), Bash(stat:*), Bash(find:*), Bash(git rev-parse:*), Bash(test:*)
---

# workdocs

作業文書（作業計画・作業記録）は gitignore されていて `git status` や gitui に出ないので、このスキルが一覧・閲覧・片付けの窓口になる。

## 対象ディレクトリ

既定は `docs/plans/`（作業計画）と `docs/agreements/`（作業記録）。プロジェクトの文書配置の規約（CLAUDE.md と、そこから参照される文書）が別の場所を指していればそちらを使う。引数で `plans` / `agreements` のどちらか、または任意のディレクトリに絞れる。

## 一覧（サブコマンド無し）

対象ディレクトリの直下にある項目（ファイルとサブディレクトリ）を一覧する。サブディレクトリは 1 項目として番号を振り、中のファイルは個別に番号を振らず、ネストした行に中身の要約（ファイル数と、ファイル名・先頭見出しから分かる種類）を書く。再帰的には降りない。サブディレクトリは 1 つの作業の文書一式（例: spec-toolkit のパイプラインが機能ごとに作る `docs/plans/<機能名>/`）で、まとまりで扱う方が選びやすいため。更新日時は中で最も新しいファイルのもの。

更新日時の新しい順に、ディレクトリをまたいで通し番号を振る。各項目は Markdown の番号付きリストで、1 行目に番号とリポジトリルートからのパス（そのままコピーして次の指示に貼れる形。装飾や省略をしない）、ネストした箇条書きに先頭の見出しと frontmatter の `status`・`updated`（無ければファイルの更新日時）。説明をパスと同じ行に続けると横に長くなって読みにくい。番号は `1.` で始め、`- 1.` のように箇条書き記号を前に置かない（Markdown では入れ子の番号付きリストと解釈され、番号が `a.` などの記号に変わって崩れる）。2 つ目以降のディレクトリも番号を 1 から振り直さず、通し番号を続ける。

```
## docs/plans/

1. docs/plans/favorite-products/
   - 4 件: 要求仕様書・機能設計書・影響分析書・実装設計書（persistence）（updated 2026-10-04）
2. docs/plans/stock-badge.md
   - 設計メモ: 在庫バッジ（updated 2026-10-03）

## docs/agreements/

3. docs/agreements/2026-10-02-herdr-toolkit-ship.md
   - 提案: herdr-toolkit プラグイン（設計書から PR までを無人で完走する ship スキル）（active, updated 2026-10-03）
4. docs/agreements/2026-09-15-implementation-design-chapter2-order.md
   - 作業合意: 実装設計書の 2 章の並び順（done, updated 2026-09-15）

操作: open <番号>... / show <番号>... / rm <番号>... / close
```

末尾の「操作:」行は毎回付ける。利用者は一覧の直後に `show 5` のように続けて指示するので、使える操作がその場で分かる必要がある。

サブディレクトリの番号に対する操作: `open` は中のファイルを 1 回のエディタ起動にまとめて開く。`show` は中のファイルごとに要点を出す。`rm` はディレクトリごとゴミ箱へ移す。

番号はこの一覧の並びを指し、次に一覧を出すまで有効。番号を受け取る操作（open / show / rm）では、先に対象ディレクトリを読み直し、その番号の位置にあるファイル名が直前の一覧と同じであることを確かめる。一覧を出していない、またはファイル名が違う（追加・削除で番号がずれた）ときは操作せず、新しい一覧を出して止まる。番号の取り違えで別の文書を消さないため。

## open <番号>...

herdr の分割ペインでエディタに開く。`test "${HERDR_ENV:-}" = 1` が偽なら、herdr の外なので絶対パスを示すだけにする。

1. `herdr pane layout --current` で自分のペインの形を見て、横に広ければ `right`、縦長なら `down` を選ぶ。
2. `herdr pane split --current --direction <向き> --cwd <リポジトリルート> --focus` を実行し、応答の `.result.pane.pane_id` を控える。読むためのペインなのでフォーカスを移す。
3. `herdr pane run <pane_id> '"${EDITOR:-vi}" <絶対パス>...; exit'` を実行する。`${EDITOR:-vi}` はペインのシェルで展開させる（単一引用符のまま渡す）ので、エディタは利用者の環境の `$EDITOR` になる。末尾の `exit` で、利用者がエディタを閉じるとシェルが終わりペインも閉じる。複数の番号は 1 回のエディタ起動にまとめて渡す。

開いたペインの ID はこの会話で覚えておき、`close` で使う。

## show <番号>...

ファイルを読み、要点を会話に出す。作業記録（agreements）では、未反映の改善点・引き継ぎ事項・残課題を抜き出して箇条書きにする（片付ける前に拾うため）。作業計画（plans）では、目的・残っているフェーズ・未決事項。

## rm <番号>...

即時削除ではなく、期限付きゴミ箱へ移す。gitignore 済みのファイルは git から復元できず、番号指定は取り違えが起こりうるため。

1. ゴミ箱は `${XDG_STATE_HOME:-$HOME/.local/state}/herdr-toolkit/trash/<リポジトリ名>/`。無ければ `mkdir -p` で作る。
2. `mv <ファイル> <ゴミ箱>/<YYYY-MM-DD>-<ファイル名>` で移し、移動先のパスを出す（戻すときは `mv` で戻す）。
3. 続けて `find ${XDG_STATE_HOME:-$HOME/.local/state}/herdr-toolkit/trash -type f -mtime +30 -delete` で 30 日より古いものを消す。ゴミ箱は取り違えに気づくまでの猶予であって保管庫ではなく、使うたびに期限切れを消すので溜まらない。
4. 移した後は新しい一覧を出す（番号が変わるため）。

利用者が番号を明示しているので確認は求めない。

## close

このスキルが開いたペインのうち、まだ残っているものを `herdr pane close <pane_id>` で閉じる。`pane_not_found` なら利用者が既に閉じている。
