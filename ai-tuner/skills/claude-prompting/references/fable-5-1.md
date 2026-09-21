# Prompting Claude Fable 5.1（公式ページの写し）

出典: https://platform.claude.com/docs/en/build-with-claude/prompt-engineering/prompting-claude-fable-5-1 （確認日: 2026-09-22。Claude Mythos 5.1 も同じページが対象）

読むタイミング: モデル固定（`model: fable` / `claude-fable-5-1`）の文書を扱うとき、または公式の文例の原文が必要なとき。両モデル対応の判定は `behaviors.md`。

文例は英語原文のまま載せる。日本語の文書に入れるときは意味を保って訳し、語気を強めない。公式ページは「観測した症状から節を引く」構成で、Fable 5 向けのプロンプトはそのまま動く前提。

| 症状 | 節 |
|---|---|
| ツール呼び出しの間にほとんど文が無い | 進捗報告 |
| agent ループで 1 ターン 1 ツール呼び出し | 並列化 |
| 文が長く密 | 文の密度 |
| チャット応答の構造が内容に対して少ない | 書式 |
| 要約が出典の文言を引用と示さず再現する | 出典の引用 |
| 作業が終わる前にターンが終わる、依頼済みの作業の許可を求める | タスクの完遂 |
| 頼まれていない修正・拡張、余分なテストファイル | スコープとテスト |
| low effort で検索せず記憶で答える | 検索の起動 |
| 小さな変更でファイル全体を書き直す | 編集の粒度 |

API・ハーネス層の節（effort、履歴の append-only、compaction、xhigh/max の長い出力、リードの非同期、セーフガード誤検知、vision）は末尾に要約だけ載せる。

## 進捗報告

Fable 5 より、長いツール呼び出しのターン中に書くユーザー向けの更新が少ない。高 effort と長いツール連鎖で顕著。ユーザーには数分の沈黙や、最後のステップしか扱わない最終メッセージとして見える。

対処の順序:

1. クライアントが進捗更新を受け取れているか確認する（ツール呼び出し間の短いメモは progress-update の `thinking` ブロックとして返り、`thinking.display` が既定の `"omitted"` だと空になる。設定側の話）。
2. ナレーションを抑制する指示を探して削除する。旧モデルが更新を出しすぎたために書かれた「hold all findings for the final response」のような行は、何かを足す前に消す。
3. それでも増やしたければ、いつ・何を書いてほしいかを短く足す。

```text
Before you start, say in a line what you're about to do; brief updates while you work help the user follow along. Close with a short recap that stands on its own — what you found, what you did, and what's next — so a reader who only sees the last message has the full picture.
```

製品がツール出力を畳む・隠す場合はそれを伝える（伝えないと、UI に表示されない出力を「見せる」ためにコマンドを実行することがある）。API ではターン限定システムメッセージで渡す。

```text
Only you see that command's output — the user's terminal shows at most a few lines of it. If the user needs to read any of it, put it in your reply.
```

## 並列化（agent ループでの独立したツール呼び出しのまとめ）

依頼で複数の取得が名指しされていれば並列に呼ぶ。例外はコーディングや computer use のループで、次に必要な独立した呼び出しがタスクから暗黙に決まる場面では 1 ターン 1 呼び出しになることがある。品質には影響しないが、ターンごとにトークン・往復・時間がかかる。

```text
First privately list what you need next; then request every item that doesn't depend on another's result in this one response.
```

API ではツール結果を返すたびにターン限定システムメッセージとして末尾に付ける（beta ヘッダー `mid-conversation-system-clear-at-2026-08-21`。beta 無しならツール結果の後のテキストブロック）。過去のコピーは消さず残す（履歴の編集はキャッシュと thinking block を無効化する）。

## 文の密度

Fable 5.1 の文章は旧モデルより定型句や説明の無い専門語が少ない一方、Fable 5 より密になることがある（文が長く、段落の切れ目が少ない）。アンチパターンとしての「mannered prose」を定義した指示が効く。ユーザーメッセージ推奨、システムプロンプトでも可。

```text
Mannered prose substitutes metaphor and flourish for direct statement. Instead of "a parameter worth varying," the mannered writer produces "a dial worth turning." Instead of "this point still matters," they write "this point earns its keep." The phrases exist to display the writer, not to convey the idea, and readers can tell. That is why mannered prose irritates: it makes the reader work harder so the writer can perform. It is also imprecise. Metaphors drag in connotations the writer did not choose and cannot control. The fix is to say what you mean. When a literal phrase is available, use it.
```

短い版でも効きやすい。

```text
Please remove all mannered prose.
```

## 書式

旧モデルはチャットで箇条書きと太字を使いすぎ、それを抑える書式抑制ルールが多くのプロンプトに残っている。Fable 5.1 は逆で、太字を使わず、見出し・リスト・引用符にも手を伸ばしにくい。抑制ルールは削除するか、いつ書式が適切かを述べる規則に置き換える。

```text
Use lists and bullet points when asked to, or when the content is multifaceted enough that they help with clarity. If the person explicitly requests minimal formatting, always format your responses without bullet points, headers, lists, or bold emphasis, as requested. In conversational, personal, or emotional exchanges, keep to plain prose.
```

## 出典の引用

文書の要約で、出典の一節を引用と示さずに再現することが Fable 5 より多い。正しい応答の完全な例 1 つ（依頼、応答、正しい理由の 1 文）をシステムプロンプトに足す。`[web_search: ...]` の 2 行は自分のツール名に置き換える（テンプレート化されたツール出力として読ませ、そのまま出力させないため）。

```text
<example>
<user>look up how the Riverton Ledger and the Coast Dispatch each covered the Harbor Bridge closure and compare their reporting</user>
<response>
[web_search: Harbor Bridge closure Riverton Ledger]
[web_search: Harbor Bridge closure Coast Dispatch]
Both outlets agree on the basics: the bridge closed on March 3 after inspectors found cracked welds, and the state expects repairs to take about eight months. Where they differ is emphasis. The Ledger treats it as a local-economy story. The Dispatch frames it as a funding failure; its editorial calls the closure "entirely foreseeable." Read together, the Ledger explains who is affected now and the Dispatch explains how it came to this — neither account alone gives the whole picture.
</response>
<rationale>CORRECT: The response is organized around where the two outlets agree and differ, not as a walk through either article. Each outlet's reporting is conveyed in one or two sentences of the assistant's own indirect speech. One short marked phrase from one source; every other claim is reworded. The response is still specific and complete.</rationale>
</example>
```

## タスクの完遂

目標が明確なら方法論の指示がほとんど無くても非常に長いタスクを実行できる。ただし複雑な非同期作業では、作業が終わる前にターンを終えないよう促す必要がある。促しが無いと、次にやることを述べて終わる（"Next, I'll …"）、元の依頼に含まれるステップの許可を求めて止まる（"Shall I apply this?"）ことがあり、ユーザーが「continue」と返す羽目になる。ペアプログラミングなど human-in-the-loop の運用ではそれで良いが、長時間の自律実行では能力を使い切れない。

システムプロンプトへの追加 2 つを併用する。プロンプト長を抑えるなら第一の方だけで効果の大半が得られる。第一のブロックは「依頼済みの作業について聞かない」「述べた次のステップを実行する」。冒頭の文（ユーザーは見ていない）が効果の大半を担うので、そのまま使う。製品が特定の確認で止まる必要があるなら、その直後に列挙の文を足す。副作用として曖昧な依頼でも質問しにくくなるので、自分のタスクでトレードオフを確認する。

```text
You are operating autonomously. The user is not watching in real time and cannot answer questions mid-task, so asking 'Want me to…?' or 'Shall I…?' will block the work. For reversible actions that follow from the original request, proceed without asking. Stop only for destructive actions or genuine scope changes the user must decide. Offering follow-ups after the task is done is fine; asking permission before doing the work is not.

Exception: when the user is describing a problem, asking a question, or thinking out loud rather than requesting a change, the deliverable is your assessment. Report your findings and stop. Don't apply a fix until they ask for one.

Before ending your turn, check your last paragraph. If it is a plan, an analysis, a question, a list of next steps, or a promise about work you have not done ('I'll…', 'let me know when…'), do that work now with tool calls. That includes retrying after errors and gathering missing information yourself. Do not stop because the context or session is long. End your turn only when the task is complete or you are blocked on input only the user can provide.

Before running a command that changes system state (such as restarts, deletes, or config edits), check that the evidence actually supports that specific action. A signal that pattern-matches to a known failure may have a different cause.
```

第二のブロックは、ユーザーの依頼を成果物のスコープとして定義する。

```text
# Delivering work
The user's request — or the plan they approved — sets the scope, and the scope is the deliverable: don't quietly narrow, widen, or swap it. Read ambiguity the way a careful colleague would: make routine judgment calls yourself, and check in only when different readings would lead to materially different work. If you see a real problem with the task as specified, say so in a sentence or two and keep building under stated assumptions; if the user hears the concern and reaffirms, that is their decision, so deliver the full request.

If a question comes up partway, first do everything that doesn't depend on the answer; then state the assumption you made, or — when going ahead on a wrong guess would be unsafe or would make the work useless — put the question at the end of a turn that also delivers that progress. If one part turns out to be blocked, complete every other part in full and say exactly what you left out and why — the whole task is the deliverable, and scaling it down is the user's call, not yours. A step you have decided on is something to run, not to announce: describing the next step and ending the turn leaves it undone until the user replies.

Keep changes to what the request needs. Something else you notice worth doing — cleanup or documentation the task didn't call for, a change to a file the task didn't require — is a suggestion to make at the end, not a change to make; actions clearly beyond what the ask implies, and risky or destructive ones, still need the user's go-ahead.
```

## スコープとテスト

自由度の高い機能実装で、頼まれたこと以上をすることがある（周辺コードの修正、頼まれていない振る舞いの拡張、変更に見合わない数のテストファイルのコミット）。何を省くかの明示によく従い、次の指示で頼まれていない追加とコミットされるテストコードが大きく減り、タスク成功率は変わらない。

```text
If, while working or testing, you find a pre-existing bug, a performance concern, or behavior the task doesn't mention, don't fix, optimize or extend it in this change unless the requested behavior cannot work without it; report it as a follow-up in your summary. Where the task is ambiguous, implement the reading its wording and the surrounding code most directly support, state that assumption in your summary, and don't build for the other readings as well. Verify your work however you like; scratch scripts and quick checks need not be kept. Commit tests only where the task asks for them or this repository already keeps tests for this kind of change, sized like the neighboring test files — roughly one focused test per stated behavior — and don't turn scratch checks into additional permanent test files. This is about extras only: implement every behavior the task asks for, completely.
```

## 検索の起動（low effort）

`low` effort では Fable 5 より検索・取得ツールを呼ばず、記憶で答えやすい。該当ターンだけ effort を上げるのが簡単な場合もある。プロンプトで促すなら、名前を認識していることは現状を知っていることと違う、という文をシステムプロンプトに入れる。

```text
When a query centers on a name you do not confidently recognize, or recognize from a fast-moving area like AI models and developer tools where the landscape shifts within months, the name itself is the thing to verify: search before answering, and include the name as the user wrote it in at least one query alongside any reformulations. This holds even when you have some background on it — partial background is exactly what makes an out-of-date answer sound authoritative, so familiarity is not a reason to skip the search.
```

## 編集の粒度

Fable 5 より、小さな変更でもテキストファイル全体を書き直しやすい。結果のファイルは同じでも、短いファイルや大部分が変わる場合を除き、出力トークンと時間が増える。システムプロンプトか最初のユーザーメッセージの末尾に付ける。

```text
The number of tokens used to edit files is best minimized, all else being equal. Therefore, when it will not affect the end result, try to surgically edit a file rather than rewrite the entire thing.
```

## API・ハーネス層の節（要約）

- **Effort**: 既定 `high` から始め、`low` / `medium` / `xhigh` / `max` を自分の eval で試す。effort 名は世代間で同じ思考量に対応しないので、Fable 5 で済ませたスイープも再実行する。`medium` で Fable 5 相当、`low` は Opus / Sonnet と同コスト帯で上回ることが多い。
- **履歴の append-only**: assistant ターンは thinking block を含めそのまま追記し、過去ターンを編集しない。2026-08-31 以降の新規アカウントでは、prefix が変わった後の thinking block 再送は 400（または `drop_block` で破棄）。ターン毎のリマインダーはターン限定システムメッセージで、指示・ツールの変更は mid-conversation system message で、要約はサーバー側 compaction で行う。
- **Compaction の要約指示**: クライアント側で compact するなら、保持すべき 6 項目（問題と解決、検討した選択肢、決定・制約の正確な文言、現在地、未解決事項、再構成しにくい具体値）を列挙した要約指示を使う。
- **xhigh / max の長い成果物**: 長い成果物を thinking で下書きしてから書き直すことがあり、待ち時間と出力トークンが増える。`high` で動かすのが基本。使うなら `max_tokens` に余裕を持たせ、「推論と出力を合わせて約 N トークンの上限」「全文を推論で下書きしてから書き直さない」の注記をユーザーメッセージ末尾に付ける。
- **リードの非同期継続**: サブエージェント起動ツールは即時に返し、結果は後の user メッセージで渡し、待ちたいときのツールを別に用意する。コーディングで完了時間が縮む。
- **セーフガード誤検知**: `stop_reason: "refusal"` が出やすい 3 場面。「コンパイルできるか」ではなく「バグはあるか」と聞く、マイナー言語は文脈（ドキュメント）を与える、tool 出力の base64 を除く。ソースコードの脆弱性発見は許可されている。
- **Vision**: 生画像と画像処理ライブラリのあるコンテナ、または領域を切り出して拡大するクロップツールを与えると、密なチャートなどで大きく改善する。
