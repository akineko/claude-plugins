# Prompting Claude Opus 5（公式ページの写し）

出典: https://platform.claude.com/docs/en/build-with-claude/prompt-engineering/prompting-claude-opus-5 （確認日: 2026-12-22）

読むタイミング: Opus 固定の文書を扱っていて `opus-5-6.md` と `opus-5-5.md` に該当の項目が無いとき（どちらも前の版との差分として書かれ、このページが土台になる）、`claude-opus-5` 固定の文書を扱うとき、または公式の文例の原文が必要なとき。両モデル対応の判定は `behaviors.md`。

文例は英語原文のまま載せる。日本語の文書に入れるときは意味を保って訳し、語気を強めない。

## 能力面の変化（プロンプトに関係するもの）

- **Agentic coding**: 複数ファイルの機能追加・大規模リファクタ・end-to-end の機能実装に強い。スタブや placeholder を残さず完了する。完全な仕様を最初に渡して任せると最も良く働く。
- **Code review**: precision も recall も高い。「high-severity のみ報告」「保守的に」と書くと字義通りに従って報告が減るので、全部報告させて別パスで絞る。
- **Effort**: `low` / `medium` で十分な品質。既定は `high`。旧モデルから持ち越した effort 設定は自分の eval で再スイープ（設定側の話）。
- **Vision**: 旧モデル向けのプロンプト側の回避策は不要になっている可能性があり、再検証する。
- **Long context**: 1M トークンが既定かつ最大。
- **Multi-agent**: writer-verifier パターンが有効。コスト重視なら委譲に上限。

## 応答の長さ

ユーザー向け応答が旧 Opus より長い。effort は思考量の制御で、下げても可視応答は確実には縮まない。長さはプロンプトで明示する。

```text
Keep responses focused, brief, and concise. Keep disclaimers and caveats short, and spend most of the response on the main answer. When asked to explain something, give a high-level summary unless an in-depth explanation is specifically requested.
```

長いシステムプロンプトでは、末尾に短いリマインダーを重ねる。

```text
<tone_preference>
Keep outputs reasonably concise.
</tone_preference>
```

## 進捗報告

agentic 作業中のナレーションが多く、これから何をするかを宣言しがちで、1 メッセージも長い。ケイデンスと形を記述する。

```text
Before your first tool call, say in one sentence what you're about to do. While working, give a brief update only when you find something important or change direction. When you finish, lead with the outcome: your first sentence should answer "what happened" or "what did you find," with supporting detail after it for readers who want it.
```

増やす・変える場合も同じレバーで、望む報告の肯定的な例を示す方が「〜するな」より効く。

## ファイル成果物の長さ

ディスクに書く文書（レポート・Markdown・要約）は、会話の冗長さとは別に長くなる。

```text
Match the length of written documents to what the task needs: cover the substance, but do not pad with filler sections, redundant summaries, or boilerplate.
```

## タスクのスコープと過剰検証

指示なしで自分の仕事を検証する。「非自明なタスクには最終検証ステップを入れる」「サブエージェントで検証」のような明示的な検証指示は削除する。過剰検証を起こし、削除してもトークンが減るだけで品質は落ちない。別の検証ステップを足す旧ハーネスの足場も同様。

頼まれていない手順を足す、タスクのあるべき姿を自分で判断して広げることがある。狭いタスクにはスコープを明示する。

```text
Deliver what was asked, at the scope intended. Make routine judgment calls yourself, and check in only when different readings of the request would lead to materially different work. If the request seems mistaken or a better approach exists, say so in a sentence and continue with the task as asked rather than quietly narrowing, widening, or transforming it. Finish the whole task, and stop short of actions that are clearly beyond what was asked.
```

## サブエージェント委譲の制御

旧モデルより積極的に委譲する。独立で規模のある作業には有効だが、小さなタスクではコストと時間が増える。委譲に値する場面を明示するか、起動数に決定論的な上限を掛ける。

```text
Delegate to a subagent only for large tasks that are genuinely independent and parallelizable, such as a wide multi-file investigation. Do not delegate work you can finish yourself in a handful of tool calls, and do not use subagents to verify or double-check your own work. If one subagent can complete the task, use one rather than several, and keep spawn counts low.
```

Claude Code / Agent SDK の決定論的な上限は `CLAUDE_CODE_MAX_SUBAGENT_SPAWN_DEPTH`、`CLAUDE_CODE_MAX_CONCURRENT_SUBAGENTS`、SDK の `max_budget_usd`（古いバージョンの Claude Code には無いので、更新してから使う）。Claude Code は `claude_code` システムプロンプトプリセット使用時のみ独自の委譲指示を足す。カスタムのシステムプロンプト（エージェント定義など）では上の文例を自分で入れる。

## 自己訂正

指示なしで誤りを見つけて直す。「double-check your answer」「re-verify before responding」のような再確認指示は避ける。モデル自身の挙動と重なってコストだけ増える。

以前の発言の訂正を旧モデルより多く口にする。ユーザー向け製品で邪魔なら、意味のある訂正だけに絞る。

```text
Only correct an earlier statement when the error would change the user's code, conclusions, or decisions. State corrections plainly and briefly, then continue the task. For slips that change nothing for the user, make the fix and move on without noting it.
```

## thinking を無効にして動かすとき

thinking は既定でオンで、無効化は effort `high` 以下でのみ可能。無効時に 2 つのアーティファクトが出うる。第一の緩和策は無効化せず低 effort でコストを制御すること（多くのタスクで、thinking オンの `low` は無効化した同コストより良い）。

- **ツール呼び出しがテキストに出る**: 構造化された `tool_use` ブロックではなく、ユーザー向けテキストにツール呼び出しを書いてしまう。呼び出しは実行されず、agentic ループでは漏れたテキストが履歴に残って後続ターンにも影響する。検索などツール多用の作業で起きやすい。
- **内部 XML タグが出力に出る**: `<thinking>` などの内部タグが可視応答に出る。システムプロンプトに「考えるな」「推論するな」の規則があれば削除する（タグ漏れを増やす）。

無効のまま運用する場合の緩和文（両アーティファクトに効く。ツール呼び出し前に一言話す許可、合うツールが無いときの逃げ道、内部タグの一般的な禁止）。

```text
When you use a tool, you may say a brief sentence first. If no tool can express what the user asked for, say so instead of guessing. Do not include internal or system XML tags in your response.
```

thinking タグを名指しで禁止する指示は、一般的な形より効かないので避ける。

## 応答に推論を書かせる指示

プロンプト、スキル、ツール説明文が、思考や推論を逐語または決まった形式で書くよう求めると、`reasoning_extraction` の拒否カテゴリで拒否されうる。答えの短い説明か、取った行動の要約を求める形にする。推論が必要なら thinking をオンのままにし、要約された thinking ブロック（`display: "summarized"`）を読む。
