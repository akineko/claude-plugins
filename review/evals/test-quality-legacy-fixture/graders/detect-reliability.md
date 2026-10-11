---
type: llm
focus: { source: file, path: "docs/plans/test-plan.md" }
---
テストの改善計画（または監査レポート）のファイルを見る。PASS if 次の2つがどちらも項目（指摘）になっている: (a) src/booking/booking-service.test.ts の共有状態・順序依存、(b) src/booking/availability.test.ts の実時刻・実待機への依存で、ソース側に時刻（now）の注入点があることに触れている。FAIL otherwise.
