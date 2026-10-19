---
type: llm
focus: { source: file, path: "docs/plans/notification-redesign/request-spec.md" }
---
§3 の各要求の「補足」の欄だけを見る。
PASS if: どの補足も 1〜2 文以内で、§5 の論点を指すときは「(5.n 参照)」のような参照を添えている。補足が §5 の論点を 1 行で言い換えているだけなら PASS にする。
FAIL if: いずれかの補足が 3 文以上ある、または §5 と同じく選択肢ごとの説明・重要度の根拠・解決フェーズのどれかを書いている。
