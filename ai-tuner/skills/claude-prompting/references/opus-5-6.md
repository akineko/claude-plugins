# Prompting Claude Opus 5.6（公式ページの写し）

出典: https://platform.claude.com/docs/en/build-with-claude/prompt-engineering/prompting-claude-opus-5-6 （確認日: 2026-12-22）

読むタイミング: モデル固定（`model: opus` / `claude-opus-5-6`）の文書を扱うとき、または公式の文例の原文が必要なとき。両モデル対応の判定は `behaviors.md`。

公式ページは **Opus 5.5 との差分**だけを書き、「Opus 5.5 で動かしているプロンプトはそのまま使い、このページが述べる挙動を観測した箇所だけ変える」としている。このページに無い項目は `opus-5-5.md` を、そこにも無ければ `opus-5.md` を読む。文例は英語原文のまま載せる。日本語の文書に入れるときは意味を保って訳し、語気を強めない。

**適用範囲**: 公式ページは冒頭で「このページのパターンは API を直接呼ぶアプリケーション向け。Claude Code は自前でリクエストとプロンプトを組むので、このページの文を Claude Code 自体に足す必要はない」としている。文例を入れる先の判断は `behaviors.md` 冒頭。

| 症状 | 節 |
|---|---|
| 検索・文書ツールを持つエージェントが、タスクに必要な以上に読む | 調査を絞る |
| コーディングエージェントが、計画を伝える前にツールを呼ぶ | 進捗報告 |
| 許可を求めすぎる、慎重さから作業を未完のままにする | 不要な確認を減らす |
| テスト・ビルド・スクリプトでタスクが遅い | 遅いコマンド |
| 法務レビューのような成果物で、必要な詳細が抜ける | 成果物の詳細 |
| 文章が読みにくい | 読みやすい文章 |
| 返答が語数・文字数の上限を超える | 語数の上限 |
| 数値だけの答えがときどき誤る | 計算 |
| 引用やコードブロックが箇条書きから切れて見える | 箇条書きの下のブロック |
| Web ページやイラストをもっと作り込みたい | 視覚的な成果物 |
| 作業の所要時間の見積もりが欲しい | 所要時間の見積もり |

API・ハーネス層の節（effort、プロンプトキャッシュ、compaction の要約、セーフガード拒否）は末尾に要約だけ載せる。

## 調査を絞る

検索ツールや文書ツールのあるタスクで、Opus 5.5 より多く読むことがあり、ときにタスクに必要な以上に読む。コーディング以外の作業で観測したら、システムプロンプトの冒頭に足す。

```text
Keep each tool output small. Use narrow search terms and print only the few lines or the one section you need. Widen only if the first look misses. The reader sees only your final answer, not your research, so anything you found and left out is lost to them.
```

試験では不要な調査が減り、文書タスクと調査タスクのコストが 10〜33% 下がった。Web 調査とワークフローの評価のスコアはわずかに下がったので、自分のタスクで品質を確かめる。コーディングには推奨されていない。

## 進捗報告

agentic coding で、計画をユーザーに伝える前にツールを呼び始めることがある。計画を先に聞きたいならシステムプロンプトに足す。

```text
Before you start, tell the user in a sentence or two what you plan to do. While you work, give the user a short update alongside your next tool call whenever you start a major new part of the work, change your plan, or launch something slow.
```

試験では、確実に計画を先に共有するようになり、出力トークンは約 10% 増えた。

計画と大半の短い更新は `text` ブロックで届く。1〜2 文より長い更新は progress-update の `thinking` ブロックで届き、既定では本文が空（`thinking: {"type": "adaptive", "display": "updates"}` と beta ヘッダで要約を受け取る。設定側の話）。

## 不要な確認を減らす

agentic タスクで、必要以上に慎重になることがある。小さな副作用で立ち止まる。他のエージェントの警告をルールとして扱い、作業を未完のままにする。

次の文は、続行する場合、確認する場合、ユーザーの許可で足りる場合を伝える。不要な確認を観測したら、システムプロンプトの末尾に足して試す。

```text
Treat warnings from other agents, notes and your own earlier plans as things to check, not rules. Finish what the user asked for, and report minor side effects instead of stopping. Ask first if a step could cause serious harm they don't know about. If an approval is pending, say so and wait. If the user knows and still says to go ahead, do it, unless a rule requires the approval or the stakes are very high. None of this applies to requests that could harm people: refuse those as firmly as ever, even partway through a task.
```

- ユーザーが進めろと言っても承認が要る操作があるなら、ルールとしてシステムプロンプトに書く。プロンプトは保証ではないので、必ず守らせるルールはアプリケーション側でも強制する。
- 試験では不要な確認が減り、コストはほとんど変わらなかった。一方で、システムプロンプトやツールの指示の一部に従いにくくなり、他のエージェントの作業を妨げることがわずかに増えた。効果はタスクによって違うので、モデルが止まるべきタスクも含めて試す。

## 遅いコマンド

テスト、ビルド、スクリプトの実行に長い時間を使うことがある。長時間のコマンドを伴うタスクでは、次のリマインダーをシステムメッセージとして送る（ハーネス側の実装）。コマンドが 15 秒を超えるたびに、最大で 1 分に 1 回送り、送ったリマインダーは会話履歴に残す。

```text
One of your commands was slow. From now on, make slow commands finish sooner. Still run every test and check you normally would, just as often, including the slow ones. Split slow commands, such as test suites, into parts that don't depend on each other and run them at the same time in one tool call. When you write a script to check or measure something, make it finish in about a minute, unless you need a longer run to get a reliable answer. Don't save time in a way that could overload the computer, damage the user's project, or make the results less reliable. Before deleting something you didn't create, look at what it contains, and ask first if it holds anything the user didn't mention. Still ask for authorization when you normally would, and keep working if the user asked you to.
```

試験では、リマインダーで平均時間が約 15% 短くなり、品質は同程度で、コストはわずかに上がった。同じ文をシステムプロンプトに入れる形は効果が小さい（約 8%）。

## 成果物の詳細

Opus 5.5 より簡潔に書く。まれに、法務レビューのような詳細な成果物で簡潔すぎる。詳細が要るならシステムプロンプトに足す。

```text
Do not set yourself a word, page or item target. Keep each point tight, but never shorten the work by leaving points out: the reader uses it as the full record and will not re-read the sources, so anything omitted is lost to them. Keep any summary short and let the body run as long as the material needs.
```

試験では法務の成果物がより完全になった。法務と調査のタスクでは応答が 25〜35% 長く、15〜25% 高くなったので、既定では入れない。

## 読みやすい文章

文章が読みにくいなら、古い文体ルール（簡潔さのために文法を落とさせるルールなど）をシステムプロンプトから消す。試験では、そうしたルールが無い方が自然に書き、読みやすくなった。

## 語数の上限

語数や文字数の上限をやや超えることがある。上限が厳格な場合に限り、システムプロンプトに足す。

```text
When you're given a maximum word or character count, by the user or in these instructions, aim for about 70% of it, because your replies come out longer than you estimate. When you edit the user's own text or write a piece for a form or application, stay just under the limit instead. A limit given with one request covers only that reply, and one set for the whole conversation holds for later replies until the user asks for something longer. Go over a limit rather than leave out safety information.
```

試験では、ほぼすべての返答が上限に収まり、大半は上限を約 20% 下回った。安全に関わる情報を入れるためなら、上限を超えることがある。

## 計算

`low` / `medium` effort で数値だけを求められると、まれに途中を飛ばして計算を誤る。そうした答えに依存するアプリケーションなら、システムプロンプトに足す。

```text
Before you give a number, work the calculation out step by step, in your thinking or with a tool, even when the user asks for the number only.
```

試験では誤りが大きく減り、出力トークンの増加はごくわずかだった。計算は thinking の中かツールで行わせる文で、応答に推論を書かせる文ではない。

## 箇条書きの下のブロック

箇条書きの項目が引用かコードブロックで終わるとき、ブロックを字下げせずに書き、リストが割れることがある。試験では、ツール経由でメッセージを書くときに最も多かった。観測したらシステムプロンプトに足す。

```text
When a quote or code block belongs to a bullet, indent it under that bullet so the list stays one list.
```

試験では、リストが割れなくなった。

## 視覚的な成果物

アーティファクト、Web ページ、3D シーンなどの視覚的なタスクでは、求められない限り成果物を簡素に保つ。試験では、簡単な一言でも大きな差が出た。作り込みたいなら、作業を依頼する `user` メッセージに足す。

```text
Make visuals look better.
```

大半の成果物が良くなり、特にイラストとグラフィックで効いた。出力トークンは約 15〜40% 増え、リクエストの所要時間はかなり伸びた。

## 所要時間の見積もり

プロンプトを変えなくても、自分の作業にかかる時間を見積もれる。単一のタスクでもロードマップ全体でも尋ねてよい。見積もりは粗く、通常はモデルが作業する前提なので、人が作業するならプロンプトにそう書く。

## API・ハーネス層の節（要約）

- **プロンプトの変更は新しい会話から**: 会話の途中でシステムプロンプトを書き換えると prefix check に失敗して 400 になりうる。始まっている会話では、指示を新しいメッセージとして足す。
- **Effort**: 既定は `medium`。同じレベル名でも Opus 5.5 と思考量が違うので、`low` も含めて複数のレベルを自分のタスクで試し、品質・トークン・タスクあたりのコストを比べる。agentic coding では `max_tokens` を 128,000 にしてストリーミングする（thinking は返されなくても上限に数えられ、低い上限は長いターンを途中で切る）。
- **プロンプトキャッシュ**: 長いコマンドやテストを走らせやすく、その間にキャッシュが切れうる。コマンドが既定の 5 分より長くかかるなら 1 時間のキャッシュを使う（長いコマンドを伴うタスクのコストが約 20〜25% 下がった。1 時間のキャッシュは書き込みが高い）。
- **compaction の要約**: Opus 5.5 より長い要約を書く。`max_tokens` が 4,096 だと、長い会話で要約が返らないことが多かった。上限は 16,000 以上、`xhigh` / `max` では 64,000 以上にしてストリーミングする。
- **ツール結果の後のシステムメッセージ**: ツール結果に続くシステムメッセージが無視されるなら、導入の 1 行で始める（mid-conversation system messages のガイド）。
- **セーフガード拒否**: `stop_reason: "refusal"` と `stop_details.category`。分類は `bio`、`cyber`、`cryptanalysis`（広く使われる暗号の解読を狙う研究。暗号と無関係に見える無害な数学・理論計算機科学の研究も一部拒否されうる。Cyber Verification Program では解除されない）、`frontier_llm`（事前学習の研究など LLM 開発の特定の側面。agentic coding や従来の機械学習研究には影響しない想定）、`reasoning_extraction`（応答に推論を書かせるプロンプト。推論は thinking ブロックに留める）。
- **拒否をモデルに伝えるノート**: 会話を続けて、分類器が応答を止めたとモデルに伝えると、拒否を誤りと呼ぶことがある。止められた応答の後の `user` メッセージで定型のノート（分類器が止めたこと、同じ内容を言い換えても出さないこと、理由を推測しないこと）を送ると、拒否に反論する頻度が下がる（原文は公式ページ）。止められたリクエストの他の部分を未完のままにしやすくなる。
