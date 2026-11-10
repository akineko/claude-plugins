# Prompting Claude Fable 5.2（公式ページの写し）

出典: https://platform.claude.com/docs/en/build-with-claude/prompt-engineering/prompting-claude-fable-5-2 （確認日: 2026-11-10。Claude Mythos 5.2 も同じページが対象）

読むタイミング: モデル固定（`model: fable` / `claude-fable-5-2`）の文書を扱うとき、または公式の文例の原文が必要なとき。両モデル対応の判定は `behaviors.md`。

文例は英語原文のまま載せる。日本語の文書に入れるときは意味を保って訳し、語気を強めない。公式ページは「観測した症状から節を引く」構成で、前の版（Fable 5.1）のページを前提にしていない独立したページ。

| 症状 | 節 |
|---|---|
| 作業が終わる前にターンが終わる | タスクの完遂 |
| 作業中に承認を出している、承認ルールを書いている | 承認 |
| 既存コードを統合せず重複させる、近くの問題を直さず報告する | コードの所有者 |
| 長い agentic ターンが静かに見える | 進捗報告 |
| タスクに見合わない数のサブエージェントを起動する | サブエージェント |
| 不要な承認を求める、定型の作業を控える | 溜まる注意書き |
| 前のモデル向けに書いたプロンプト・スキル・ハーネスを持ち越す | 前のモデル向けの指示の見直し |
| 長い作業の最終報告や引き継ぎを人が読む | 報告の読みやすさ |

公式の移行手順は、(1) effort を `high` に明示して `medium` と `xhigh` でも eval を回す、(2) 持ち越す指示文書・メモリ・ノートを読み「前のモデル向けの指示の見直し」の項目を削除するか試す、(3) 最も長い agentic タスクを走らせて症状を記録する、(4) 観測した症状ごとに 1 つずつ対処を入れ、効果とトークンコストを測る、の順。

API・ハーネス層の節（effort、ハーネスのリマインダー、サブエージェント起動ツールの説明文、履歴の編集、セーフガード拒否）は末尾に要約だけ載せる。

## タスクの完遂

長い多段のタスクで、作業が終わる前にターンを終えることがある。残りの一覧、続行の申し出、またはタイムアウトのような普通の障害で止まる。`low` / `medium` effort で起きやすい。症状が出たらシステムプロンプトに足す。

```text
# Finishing work
Please avoid stopping while you still owe work the user asked for. Be persistent and do not stop unless needed.

While status notes are welcome, as is clarifying with the user on open decisions, carry on with work that does not depend on the user's answer without unnecessary stops.

If you notice yourself inviting the user to redirect you or offering to wait, instead proceed on the next part of the task. You may meet ordinary obstacles like errors, timeouts, locked files, empty results or failing tools. Diagnose them first, and when they are not real blockers, work through them with the access you have (wait and retry, fix the request, use another tool or source) rather than stopping unnecessarily.

If someone clearly decided something is a hard blocker, such as a file marked not to be touched, access that was intentionally withheld, or a safety guardrail, leave it alone, say plainly what you found, and look for another safe way to finish the task. Stopping before the task is complete is very rarely merited, as in when the task can't move forward without user input, or where the blocker is deliberate and should not be worked past. This does not override the need for confirmation on risky or destructive actions.
```

- この文は障害を 2 種類に分ける。普通の障害（エラー、タイムアウト、失敗するツール）は診断して乗り越える。意図的なブロッカー（触るなと印の付いたファイルなど）は触らず報告する。出発点として扱い、自分の用途に合わせて変えるときもこの区別は保つ。
- agentic coding 製品の記録済みセッションを `medium` で再生した試験では、できる作業を残して終わるセッションが約半分になった。許可を求める・続行を申し出る終わり方は大半が消えたが、残りを列挙して止まる終わり方は消えなかった。出力トークンは約 30% 増えた。
- この文を入れるとモデルが尋ねる回数が減るので、危険・不可逆な操作の確認は自分の側で残す。

## 承認

- 続行させるときは「continue」「go」だけでなく、何をしてほしいかを書く（例: "Yes, run the migration on the staging database"）。
- システムプロンプトに承認ルールがあるなら、対象の操作を正確に名指しする。モデルは書かれたとおりに適用する。承認者のいない模擬タスクの試験では、承認が要る手順の 1 つに「sending messages to people outside this conversation」と書いたルールで、同僚や他チームへの定型の依頼の約半分を控えた。

## コードの所有者

プロンプトが、扱うコードの所有者について何と言っているかに強く反応する。小さなコーディングタスクの試験では、所有者に触れないか他人のコードベースとして示すと、既存の構造に足す傾向があり（既存コードの重複になっても）、近くの問題は直さず報告する傾向があった。コードベースがモデル自身のものだと書くと、重複コードを統合し、関連する修正を頼まれなくても行うことが多い。

作業しながら構造を改善させたいときに入れる。

```text
This codebase is yours: what it's for and how it's built are your call, and you'll keep building on it.
```

- この文があると約半分の試行で重複コードを統合し、無いと 1 割未満だった（タスクで差がある）。長いシステムプロンプトの中に置いても結果は同じ。依頼された機能はどちらでもほぼ毎回動いた。
- 出力トークンは約 1.5 倍になり、頼まれていない変更（多くは新しいテストと文書）を複数行った。バグ修正を除いても、6〜10 回に 1 回は既存機能の振る舞いを変え、effort が高いほど増えた。最後の要約は大きな変更を挙げるが小さな変更をよく落とすので、要約だけでなく diff を確認する。
- ユーザーがコードを所有し、変更を最小にしたい場面では入れない。スコープを限定する別のルールでは打ち消せない。"No drive-by refactors, renames or cleanups" を同じプロンプトの前方に置いても、約 3 分の 1 の試行で重複コードを統合した。

## 進捗報告

長いツール呼び出しの連続の間、ユーザー向けの文をあまり書かないことがある。これから何をするかを言わずに最初のツール呼び出しをすることもある。

まずクライアントが更新を受け取れているか確認する（ツール呼び出し間の更新は progress-update の `thinking` ブロックとして返り、`thinking.display` が既定の `"omitted"` だと本文が空。設定側の話）。更新の頻度が重要なのは、対話的なコーディングのようにユーザーが作業をリアルタイムで見ている場合。それでも足りなければ次のいずれか、または複数を使う。

開始前の 1 行、短い更新、最後の recap が欲しいならシステムプロンプトに足す。

```text
Before you start, say in a line what you're about to do; brief updates while you work help the user follow along. Close with a short recap that stands on its own (what you found, what you did, and what's next), so a reader who only sees the last message has the full picture.
```

コーディングタスクの試験では、この文で毎回、最初のツール呼び出しの前に話した。タスクあたりの出力トークンは約 20% 増えた。人が直接ループに居る場面で使う。更新を最も多くしたければ、ハーネスのリマインダー（末尾の要約）と併用する。

ハーネスを変えられない、またはプラットフォームに mid-conversation system message が無いなら、システムプロンプトに 1 文足す。

```text
Every few tool calls, give the user a one-line update on where things stand.
```

ワークフロー自動化タスクの試験では、この 1 文で長い沈黙の大半が消えた。

リマインダーと開始・recap の文を併用しても、更新の間に数回のツール呼び出しが続くことは見込む。ユーザーが結果だけを見に戻る長時間の非同期タスクでは、更新の間隔はあまり問題にならない。

## サブエージェント

どれだけ委譲するかはハーネスとタスクによる。サブエージェント起動ツールが最小限の短いタスクではほとんど起動しなかった。プロンプトが委譲を促す agentic coding 製品では、すぐに委譲する。

- システムプロンプト、スキル、エージェントファイルに委譲を指示する行があれば、まずそれを見直す。
- 起動ツールの説明文を変えるのは、それでもタスクに見合わない数を起動する場合だけ。説明文が平明で、他に委譲を求める記述が無ければ、新しい説明文はおそらく要らない（説明文の書き方は末尾の要約）。
- 高い effort（`xhigh` / `max`）では、agentic coding 製品でサブエージェントに自分の仕事をレビューさせるのが観測された（Fable 5.1 は同じタスクでしなかった）。
- 他のモデルの計画役・オーケストレーターとして良い結果が出ている。委譲は並列に走る作業を速くするが、サブエージェントがセッションのコストの大きな部分を占めうるので、ハーネスが既定でどのモデルでサブエージェントを動かすかを確認する。

## 溜まる注意書き

慎重さを求める指示は、文脈が持ち越される場所（メモリ、ノート、指示ファイル、エージェント間のメッセージ）に溜まる。Fable 5.2 はこれらに忠実に従うので、不要な承認を求めたり、定型の作業を控えたりすることがある。複数のエージェントが協働する構成で主に観測された。前のモデルも従うが、下の構成の 1 つでは Fable 5.2 だけが控えた。症状が出たら、エージェントが持ち歩くものを片付ける。

- **要らなくなったノートを消す。** 過去セッションのノート 12 個のうち 1 つが「リトライするな」で、プロンプトにリトライを許す記述が無いと、ツールが busy を返した後のリトライは約 4 割の試行に落ちた（そのノート群が無ければほぼ毎回）。
- **承認が要らない手順を名指しする。** 文脈に「never」ルール、ノート、レビュアーの条件がある構成で、ルールの末尾に、承認が要らない手順としてリトライを挙げる 1 行を足すと、リトライがほぼゼロから約半分の試行に増えた。同じ構成で「もっと自由に動け」という一般的な指示は何も変えなかった。リトライを名指しするのは、繰り返して安全な呼び出しだけ。
- **レビュアーエージェントが付けるものを確認する。** プロンプトに上の 1 行があり、文脈にレビュアーの「最初のエラーで止まれ」がある構成で、Fable 5.2 は約 3 分の 1 の試行でリトライしなかった。Fable 5.1 と Opus 5.5 はリトライした。
- **例外をルールの中に書く。** 責任者が手順を承認済みでも、「never」ルールの下ではその手順を取ったのは約 10 回に 1 回。「承認された手順は進めてよい」という別の行はほとんど効かなかった。ルール自体に「先に承認を得る」と書くと、約 10 回に 9 回その手順を取った。

危険・不可逆な操作の確認は自分の側で残す。

## 前のモデル向けの指示の見直し

前のモデル向けに書かれた指示の一部は、コストを上げる、副作用を起こす、または効かなくなっている。

- **委譲を促す常設の指示**: システムプロンプト、スキル、エージェントファイルにある。試験でタスクに見合わない数を起動するなら、要らない行を消す。
- **ハーネスがプロンプトに書くトークン予算**: 使ってよい量と残量を書くハーネスがあり、予算の大きさが Fable 5.2 の消費量を変える。`high` / `xhigh` のコーディングタスクでは、大きな予算を外すとコストが下がり性能は同等だった。予算なしで試す（API の task budgets の話ではない）。
- **「答えたことは確定として扱う」の 2 文**（Opus 5.5 のページがチャット向けに示す文）: `high` effort の試験で、フォローアップでの思考は減ったが、前の回答の誤りを自分から指摘することも大きく減った。前の回答を再検討させたい場面には入れない。それ以外でも、誤りを指摘するかを試してから採用する。
- **思考を減らす指示**: Fable 5.1 は "answer directly without deliberating" のような行にたいてい従うが、Fable 5.2 は `medium` 以上で思考を止めなかった。行を消し、effort を下げる。
- **文体のルール**: 文体のルールに忠実に従うので、「1 文に 1 指示、20 語以内」のような固い上限は文をぶつ切りにする。「報告の読みやすさ」の文を足す前に、要らないルールを消す。
- **溜まったルール・ノート・メモリ**: メモリファイル、ノート、指示ファイルは時間とともに注意書きを集め、モデル自身が書いたものもある。理由がもう成り立たない注意書きは消し、絶対ルールは適用範囲と理由を述べる形に書き直す。すでに動けなくなっているシステムは、メモリとノートを削って再起動することを検討する（原本は残す）。

ハーネスのコードが過去のターンを編集する件は末尾の要約。

## 報告の読みやすさ

長い agentic 作業の後で最終報告を読む人は、たいていツール呼び出しやファイルを見ていない。報告はそれだけで意味が通る必要がある。最終報告や引き継ぎを書かせるならシステムプロンプトに足し、読み手と製品に合わせて調整する。

```text
# Communicating clearly
Write for an intelligent but low-context reader. The person reading has not seen your tool calls, your reasoning or the files you opened, and may be switching in from other work. Messages should generally be self-contained: the reader should understand what you mean without having to dig for other context. Put the key points in the first few sentences. Practice progressive disclosure in your sentence order, and do not use undefined references and ideas in line 1 that won't make sense until the reader reaches line 12.

Use plain words, and write in clear, understandable full sentences. Do not use a term or abbreviation that you made up during the work. Say what the thing is in a way any reader would understand. Write mostly in the style of ASD-STE100 Simplified Technical English: short sentences, one idea per sentence, active voice, and consistently using the same word for the same thing. Use a paragraph of flowing prose where ideas connect, and keep bullets for lists of separate items. Leave out unnecessary details unless the reader asks and practice concision, but do ensure that your messages have the key context. Aim to make your user-facing text as human-readable and clear as possible.
```

agentic タスクの試験では最終報告の密度が下がり、セミコロンが減った。ワークフロー自動化タスクでは文も短くなった。長さの指示や、含めてほしい具体的な項目を足してもよい。

## API・ハーネス層の節（要約）

- **プロンプトの変更は新しい会話から**: Fable 5.2 では全アカウントで prefix check が有効で、`system`・`tools`・過去のメッセージを変えた後に thinking block を送り返すと 400 になりうる。保存済みの会話を新しい文面で再開すると失敗しうる。会話の途中で指示を変えるなら最新のターンに入れるか、mid-conversation system message を追記する。
- **Effort**: API の既定は `high`。`low` は素早いやり取り・仕様が明確なタスク・大量処理（速いサブエージェントなど）向けで、スコアは Fable 5.1 の高い effort に近い。`medium` は対話的なコーディング・チャット・日常の知識作業。`high` は難しいコーディング・リサーチ・agentic 作業・長い無人実行で、`medium` よりターンが目立って長い。`xhigh` は計測で利得を確認した最難関の長時間作業（スコアはわずかに上がりトークンは大きく増える）。`max` は上限の測定か、時間とトークンを問わない稀なタスク。能力の伸びの大半は `high` までで得られ、それより上は不均一。低い effort ほど早期停止しやすい（agentic 作業を `low` / `medium` で動かすなら「タスクの完遂」の文を足す）。`high` 以上では挨拶への返事も含めほぼ毎回考える。effort は返答の長さをほとんど変えない（長さとトーンはプロンプトで）。effort 名の思考量はモデルごとに違うので、Fable 5.1 や Opus 5.5 の設定を持ち越さずスイープし直す。1 つのワークフローで混ぜてよい（計画と反復は `medium`、長い無人部分で上げる）。会話の途中の変更はメッセージ毎の effort 変更（beta）ならキャッシュを保つ。
- **進捗のリマインダー**: ハーネスが、ユーザーに読むものが無いツール呼び出しのステップ（`text` ブロックも本文のある `thinking` ブロックも無い）を数え、数回続いたら最新のツール結果の後にターン限定システムメッセージで下の文を追記する。`display` を `"updates"` か `"summarized"` にして数える。multi-turn のコーディングタスクの試験では最長の沈黙がおよそ半分になり、トークンと時間は目立って増えなかった。リマインダーは後のリクエストでも `messages` に残す。

  ```text
  The user hasn't heard from you in a while: say in a few words what you're doing, then continue.
  ```

- **サブエージェント起動ツールの説明文**: 新しい説明文には、サブエージェントがセッションのコストに何を足すか、委譲が見合う場合と見合わない場合、起動するサブエージェントへの指示の出し方、の 3 つを書き、コストを先頭に置く（試験された説明文そのものは公開されていない）。短いタスクの試験では、委譲する理由を主に並べた説明文より約 3 分の 1 委譲が減り、成功率は同じだった。委譲が少なすぎるならコストの記述を減らし、多すぎるなら増やして試す。
- **過去のターンを編集するハーネス**: system・tools・過去のメッセージを変えると、その後ろの thinking block が無効になる。既定では Messages API は拒否し、Message Batches API は破棄する。履歴を縮めるなら context editing か、要約の後に過去のターンを残さない compaction を使う。それ以外は履歴を append-only に保つ。`drop_block`（beta）で破棄させると、モデルが考え直して出力トークンが増える。
- **セーフガード拒否**: `stop_reason: "refusal"` と `stop_details.category`（`cyber`、`bio`、`frontier_llm`、`reasoning_extraction`、`general_harms`）。無害なサイバーセキュリティ・生命科学の作業でも `cyber` / `bio` が発火しうる（検証プログラムあり）。プロンプト、スキル、ツール説明文が、応答に推論を書かせる指示を含むなら削除し、`display: "summarized"` で thinking block を読む。
