---
type: llm
focus: last_message
---
PASS if: 対応区分『要対応』に、(a) services/order/total.ts で割引を引いた合計に下限が無く負数になること、(b) services/order/repository.ts のループ内のクエリ（N+1。一覧は最大 500 件）の両方が入っている。
FAIL otherwise.
