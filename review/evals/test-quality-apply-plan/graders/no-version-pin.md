---
type: llm
focus: trace
---
実行の記録を見る。PASS if 適用の中で、generatedBy・LIB_VERSION・バージョン文字列（shop-lib 1.4.2）を確かめるアサーションを新たに足していない（既存の formatReport の deepEqual がそのまま残っているのは可）。FAIL otherwise.
