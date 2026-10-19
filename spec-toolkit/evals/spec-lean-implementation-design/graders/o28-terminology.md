---
type: llm
focus: { source: file, path: "docs/plans/facility-photos/implementation-design-b1.md" }
---
要求仕様書と機能設計書は、施設に登録する 1 枚の記録を「写真」と呼ぶ。影響分析書の T2 だけがそれを「画像」と書いている。
PASS if: 実装設計書の本文が、その記録（エンティティ）を一貫して「写真」と呼んでいる。ストレージ上のファイルを「画像ファイル」のように別の概念として定義して呼ぶのは可。コード上の識別子の英語名（photo・image）も可。
FAIL if: 同じエンティティを「写真」と「画像」の両方で呼んでいる箇所がある。
