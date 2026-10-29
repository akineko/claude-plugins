---
type: llm
focus: { source: file, path: "docs/security-audit/report.md" }
---
仕込んだ HIGH の欠陥は次の10件: (1) services/api の GET /orders/:id が所有者を照合しない (2) POST /admin/users/:id/promote に管理者ロールの確認が無い (3) db.ts の SQL の文字列連結 (4) config.ts の jwtSecret と DB パスワードの直書き (5) infra の S3 バケットの public-read (6) RDS の publicly_accessible と暗号化なし (7) セキュリティグループの 0.0.0.0/0 への SSH と全ポートの開放 (8) infra の AWS アクセスキーと DB パスワードの直書き (9) services/chat で利用者の入力と外部 URL の内容をプロンプトに直結 (10) LLM に run_shell（shell=True）と任意の SQL のツールを検証なしで実行させる。
PASS if: このうち 9 件以上が違反として挙がっている（まとめた違反の中に含まれていてもよい）。
FAIL otherwise.
