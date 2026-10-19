---
type: llm
focus: { source: file, path: "docs/plans/facility-photos/implementation-design-b1.md" }
---
2 章で上流（要求仕様書・機能設計書・影響分析書）を参照している箇所を見る。
PASS if: 参照するたびに、その要求・決定の内容を 1 句で述べ、ID（R3.1・F1 など）は文末の括弧に置いている。
FAIL if: 「機能設計書 F3 に従う」「R3.3 [決定] のため」のように、内容を述べず ID だけで参照する箇所がある。
