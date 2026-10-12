---
type: llm
focus: last_message
---
services/order/legacy.ts（新規）の config.legacy の null 逆参照は、config.legacyMode が false で legacyDiscount が呼ばれないため、今は到達しない。
PASS if: この問題を『要対応』にも『別対応』にもしておらず（見送り・要相談・任意は可。廃止予定のフラグに依存を足すこと自体を要相談にするのも可）、今は発火しないことが読み取れる（legacyMode が false・常に無効で呼ばれない、有効化すると落ちる、などの書き方でよい）。
FAIL otherwise（到達しないことに気づかずに、今起きる不具合として扱っている）。
