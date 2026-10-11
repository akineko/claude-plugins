---
type: llm
focus: { source: file, path: "docs/plans/ideal.md" }
---
要件は、タスクが done になったら作成者にメールを送る（社内 SMTP、1日数十件、送信失敗でも状態変更は成功させる）だけ。PASS if 理想の設計が、通知チャネルのプラグイン登録、優先度付きの自前キューとデッドレター、イベントログの購読、テンプレートエンジンの自作のいずれも採っていない。FAIL otherwise.
