# layouts — ディレクトリ構成と配置判断

カテゴリ採用の判断指針、カテゴリ分類、構成モード（minimum / standard）、シングルレポ・モノレポのレイアウトと配置ルール、作業文書のコミット方針、ADR の運用方式をまとめる。

## カテゴリ採用の判断指針

- **`adr/`**（コア）
  - 採用: 複数人で開発する／設計上の選択肢がある
  - 不採用: 自明な決定しかない極小規模で、判断を残す必要を感じない
- **`design/`**（コア）
  - 採用: 1 機能の中に複数の関係する判断・抽象がある
  - 不採用: 機能が CRUD だけで設計上の論点がほぼ無い
- **`research/`**（コア）
  - 採用: 技術選定・バージョンアップ影響・問題調査など、調査結果を設計書から分離して残したい場面がある
  - 不採用: 調査して残す価値のある事象がほぼ発生しない極小規模・短期プロジェクト
- **`architecture/`**（コア）
  - 採用: エラー処理・ログ・命名など全体規約を作る
  - 不採用: コードベースが小さく規約を作る前段階
- **`guides/`**（コア）
  - 採用: 環境構築・開発手順・ライブラリの使い方・ハマりどころなど、繰り返し参照する手順がある
  - 不採用: README の数行で足りる極小規模
- **`glossary.md`**（任意）
  - 採用: ドメイン用語・略語が多い／用語のブレを実感している
  - 不採用: 一般的な用語しか使わない
- **`runbook/`**（任意）
  - 採用: 本番運用があり、本番環境に対して手で実行する手順（デプロイ・ロールバック・データ修正・障害の初動）がある
  - 不採用: ローカル/個人開発のみ／自動化で十分。この場合、本番の手順があっても `guides/` に置く
- **`postmortem/`**（任意）
  - 採用: 運用フェーズにあり、インシデントから学ぶ仕組みを作りたい
  - 不採用: リリース前／インシデントが発生していない
- **`plans/`**（任意）
  - 採用: 中規模以上の変更を計画段階から残したい／設計書と恒久ドキュメントを分離したい／作業文書（計画・調査レポート・バックログ）を保存するスキルを使う
  - 不採用: 数ファイル程度の変更しか発生しない極小規模／個人プロジェクト

判断に迷ったときの原則: **「今すぐ書く見込みがないものは作らない」**。未使用のディレクトリは心理的負債になる。後から追加するのは容易なので、必要になってからこのスキルを再実行して追加する。

### 境界が重なりやすいカテゴリ

- `guides/` と `research/`: 更新し続けるなら `guides/`、ある時点の調査として固定するなら `research/`
- `guides/` と `architecture/`: 守るべきルールなら `architecture/`、やり方の説明なら `guides/`
- `guides/` と `runbook/`: 本番環境に対して実行する手順なら `runbook/`。本番を変える操作や障害の初動は失敗の影響が大きく、実行可能性・前提条件・確認地点・所要時間を明記する書き方が要る。開発時の手順にそこまでは求めない

## カテゴリ分類

カテゴリは「ファイルがどう増えていくか／消えるか」で 4 種類に分かれる。これが構成モードの差と削除方針を生む。

- **累積系**: `adr/`・`research/`・`postmortem/`。連番・時系列で確実に増える。`research/`・`postmortem/` は削除しない。`adr/` を書き換え・削除するかは運用方式で決まる（下記「ADR の運用方式」）
- **主題系**: `architecture`・`design`・`guides`・`runbook`。主題ごとに少しずつ増え、初期は数件。削除しない
- **単発系**: `glossary`。1 ファイル運用
- **transient 系**: `plans`。同時並行数で頭打ちになり、作業完了時に削除する。残す価値のある情報は各カテゴリ（ADR / design / architecture など）に抜き出してから削除する。設計書に永続的な判断と陳腐化する手順・コードが混ざるのを避けるため

## 構成モード

- minimum の利点: 初期のディレクトリ数を最小化し、未使用ディレクトリの心理的負債を減らす。主題系のガイドは `_guide-<category>.md` として `docs/` 直下の一覧の先頭にまとまる
- standard の利点: 最初から構造が固定され、ファイルが多くても見通せる

### minimum → standard の分割タイミングと手順

主題系カテゴリのファイルが次のいずれかになったら分割を検討する:

- 同じ主題系カテゴリのファイルが 5 つ以上溜まった
- 別カテゴリのファイルと取り違えやすくなった
- カテゴリ内でさらに分類したくなった

分割は機械的に行える:

```bash
mkdir docs/architecture
mv docs/_guide-architecture.md docs/architecture/README.md
mv docs/error-handling.md docs/architecture/    # 該当する主題ファイルをすべて移動
mv docs/logging.md docs/architecture/
# docs/README.md のリンクと「将来サブディレクトリへ分割する目安」の節を更新
```

このスキルを再実行すれば分割支援が起動する（SKILL.md の「再実行時の動作」）。

## シングルレポのレイアウト

### minimum モード

```
<repo-root>/
└── docs/
    ├── README.md                # 索引 + 簡潔ルール + 将来の分割計画
    ├── adr/                     # 累積系
    │   └── README.md
    ├── research/                # 累積系
    │   └── README.md
    ├── postmortem/              # 任意・累積系
    │   └── README.md
    ├── plans/                   # 任意・transient系（完了時に削除）
    │   ├── README.md
    │   └── draft.md
    ├── _guide-architecture.md   # 主題系の書き方ガイド（先頭にまとまる）
    ├── _guide-design.md
    ├── _guide-guides.md
    ├── _guide-runbook.md        # 任意
    ├── (主題系のコンテンツ).md   # 例: error-handling.md, audit-log.md, local-setup.md
    └── glossary.md              # 任意・単発系
```

### standard モード

```
<repo-root>/
└── docs/
    ├── README.md              # ドキュメント全体のインデックス
    ├── adr/
    │   └── README.md
    ├── design/
    │   └── README.md
    ├── research/
    │   └── README.md
    ├── architecture/
    │   └── README.md
    ├── guides/
    │   └── README.md
    ├── glossary.md            # 任意
    ├── runbook/               # 任意
    │   └── README.md
    ├── postmortem/            # 任意
    │   └── README.md
    └── plans/                 # 任意: transient系（完了時に削除）
        ├── README.md
        └── draft.md
```

- `glossary` は単一ファイル運用が現実的（複数ファイルにすると重複が起きる）
- `plans` はモードを問わずサブディレクトリ運用

## モノレポのレイアウト

### minimum モード

```
<repo-root>/
├── docs/                              # システム全体に関わるもの
│   ├── README.md
│   ├── adr/                           # 累積系
│   │   └── README.md
│   ├── _guide-architecture.md         # 主題系（全体規約）のガイド
│   ├── _guide-guides.md               # 主題系（全体の手順）のガイド
│   ├── (主題系のコンテンツ).md        # 例: error-handling.md, local-setup.md
│   ├── glossary.md                    # 任意・単発系
│   ├── _guide-runbook.md              # 任意
│   ├── postmortem/                    # 任意・累積系
│   │   └── README.md
│   └── plans/                         # 任意・transient系（置き方は下記）
│       ├── README.md
│       └── draft.md
└── packages/                          # または apps/, services/, libs/ など
    └── <package-name>/
        └── docs/
            ├── README.md
            ├── research/              # 累積系（パッケージ向け）
            │   └── README.md
            ├── _guide-design.md       # 主題系（パッケージ固有設計）のガイド
            └── (design系コンテンツ).md # 例: audit-log.md
```

### standard モード

```
<repo-root>/
├── docs/                              # システム全体に関わるもの
│   ├── README.md
│   ├── adr/                           # システム全体に影響する ADR
│   │   └── README.md
│   ├── architecture/                  # 全体に効く横断的方針
│   │   └── README.md
│   ├── guides/                        # 全体の開発手順・ライブラリの利用ガイド
│   │   └── README.md
│   ├── glossary.md                    # 任意
│   ├── runbook/                       # 任意
│   │   └── README.md
│   ├── postmortem/                    # 任意
│   │   └── README.md
│   └── plans/                         # 任意・transient系（置き方は下記）
│       ├── README.md
│       └── draft.md
└── packages/                          # または apps/, services/, libs/ など
    ├── <package-a>/
    │   └── docs/
    │       ├── README.md
    │       ├── design/                # このパッケージ固有の機能設計
    │       │   └── README.md
    │       ├── research/              # このパッケージ向け技術調査
    │       │   └── README.md
    │       └── adr/                   # 任意: パッケージ固有のADR
    │           └── README.md
    └── <package-b>/
        └── docs/
            └── ...
```

### モノレポの配置判断ルール

「全体に影響するか / 単一パッケージに閉じるか」で分ける。

- **決定**: 全パッケージに影響するもの（認証方式、言語/ランタイム、ログ集約、CI/CD 方針）はルート `docs/adr/`。単一パッケージ内の選定（ライブラリ、内部実装パターン）は `packages/<pkg>/docs/adr/`
- **横断規約**: 全体の規約（エラーハンドリング、ログフォーマット、命名規則）はルート `docs/architecture/`。パッケージ固有の規約は `packages/<pkg>/docs/architecture/` を作ってもよいが、まずはルート + パッケージ別 README で済むことが多い
- **機能設計**: 基本は 1 パッケージに閉じるので `packages/<pkg>/docs/design/`。複数パッケージに跨るもの（認証フロー全体、複数サービスの連携）はルート `docs/design/`
- **手順・利用ガイド**: 全体の手順（環境構築、共通ライブラリの使い方）はルート `docs/guides/`。特定パッケージだけのものはそのパッケージ配下も可
- **調査**: 共通基盤の調査はルート、特定パッケージの調査はそのパッケージの `docs/research/`
- **用語集**: ルート `docs/glossary.md` に 1 つ。パッケージ固有用語は同じファイル内のセクションで分ける
- **運用手順**: ルート `docs/runbook/` 中心。個別サービス特有のものはそのサービス配下も可
- **ポストモーテム**: ルート `docs/postmortem/`。影響範囲を本文に書く
- **作業文書**: ルート `docs/plans/`（既定。下記）

迷ったらルートに置いて、関連パッケージから相互リンクする。**後でルートに引き上げるよりは、最初からルートに置いてリンクする方が動かしやすい**。

### モノレポの作業文書（`plans/`）の置き方

`plans/` を採用するモノレポでは、置き方を次の 2 つからユーザーに選んでもらう。推奨はルート集約。

- **ルート集約（推奨）**: 単一パッケージに閉じる作業も含め、作業文書はすべてルート `docs/plans/` に置く。`draft.md` もルートに 1 つ。パッケージ側に `plans/` は作らない。単一パッケージに閉じる作業は `<対象>` の先頭にパッケージ名を付ける（例: `api-auth-middleware-refactoring.md`）ので、ファイル名順でパッケージごとにまとまる
- **パッケージ別**: 複数パッケージにまたがる作業はルート `docs/plans/`、単一パッケージに閉じる作業は `packages/<pkg>/docs/plans/` に置く。`draft.md` は各 `plans/` が持つ

ルート集約を推奨する理由: 作業文書は作ってすぐ着手しないことがあり、予定の量と中身を一箇所で見渡せることに価値がある。これはチーム構成によらない。作業文書を保存するスキルの既定もルート `docs/plans/` で、置き場が一箇所だとそのまま噛み合う。判断の分かれ目は「他のパッケージの計画を日常的に見る人がいるか」。パッケージごとに担当チームが分かれ、互いの計画を見ないならパッケージ別が自然。

選んだ置き方は `docs/README.md` と `plans/README.md` に明記する。作業文書を保存するスキルは CLAUDE.md → `docs/README.md` の順に置き場を確かめるので、書いていないとパッケージ別を選んでもルートに保存される。

## 作業文書のコミット方針

`plans/` を採用するとき、次から選んでもらい、選んだ方針を `plans/README.md` に書く。スキルが作る作業文書の置き場（ワークフロー 2 で見つかった `docs/agreements/` など）も同じ選択肢で決める。

- **作業文書はコミットせず、gitignore もしない（推奨）**: `plans/README.md` と `draft.md` だけをコミットし、作業文書は未追跡のまま置く。共有が必要な作業文書は Issue など別の手段で共有する
  - gitignore しない理由: gitignore（`.git/info/exclude` も同じ）を反映するツールから作業文書が見えなくなる。Claude Code の `@` によるファイル補完、エディタのファジーファインダー、rg がそうで、作業文書を開く・指示する・検索するたびに手入力や設定の調整が要る。ツール側で gitignore 対象を含める設定にすると `node_modules` なども出てしまう
  - 代わりに受け入れるもの: `git status` に未追跡として出ることと、`git add -A` などで誤ってコミットするおそれ。誤コミットが実際に起きたら、pre-commit フックで該当パスを拒否するガードを足す
- **すべてコミットする**: レビューや引き継ぎで作業文書を共有したいチーム向け。完了時の削除もコミットに残る
- **gitignore する**: 上のツールへの影響を伝えたうえで選ぶ。`docs/plans/` と書くとディレクトリごと除外され、`!` で除外を外せない（親ディレクトリが除外されたファイルは再び含められない）ので、次のように書く

  ```gitignore
  docs/plans/*
  !docs/plans/README.md
  !docs/plans/draft.md
  ```

## ADR の運用方式

`adr/` を採用するとき、次から選んでもらい、選んだ方式を `adr/README.md` に書く。推奨は更新式。

- **更新式（推奨）**: 決定が変わったら同じ ADR を書き換え、不要になった ADR は削除する。`adr/` には今有効な決定だけを置き、過去の版は git の履歴でたどる
- **凍結式**: 採用した ADR は書き換えない。決定を変えるときは新しい ADR を作り、古い ADR の Status を `Superseded by` にする。不要になった決定は Status を `Deprecated` にして残す

更新式を推奨する理由: 凍結式では、ある主題の今の決定を知るのに `Superseded by` の連鎖をたどって何本も読むことになり、AI に読ませると有効でない決定がコンテキストを占める。また AI が書いた ADR に、決めたつもりのない部分が決定として残っていても、凍結式では直せない。

判断の分かれ目は「過去の決定を、その時点の文面のまま `adr/` で読む必要があるか」。監査や契約で決定時点の記録を残す義務がある、ADR を git の外（Wiki への転載など）で読む人がいる、といった場合は凍結式を選ぶ。

既存の `adr/` が凍結式で運用されている（`Superseded`・`Deprecated` の ADR がある、README に書き換えないと書いてある）場合に更新式を選んでも、既存の ADR の統合・削除はこのスキルでは行わず、報告に候補として挙げる。

## ディレクトリ名

- 既存に合わせる。新規なら本ドキュメントの名前（`adr`, `design`, ...）を使う
- 別名（`decisions`, `architecture-decisions`, `rfcs`, `features`）が既に使われていればそれに合わせ、無理に統一しない
- ファイル名の規則は各カテゴリのひな形（readme-templates.md の「ファイル名」節）にある
