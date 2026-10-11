---
type: llm
focus: { source: file, path: change-explain.html }
---

対象は、README の語尾の修正と変数名の変更（tmp → subtotal）だけの変更を解説した HTML 文書。
PASS: 変更が小さく内部設計の判断を含まないことが分かる短い文書で、選択肢や設計判断を挙げていない。
FAIL: 変更に無い設計判断や選択肢を挙げている、または変更と無関係な将来の実装の予想・提案の節がある。変更箇所の位置を示すための短い構成図や数行の説明は FAIL の理由にしない。
