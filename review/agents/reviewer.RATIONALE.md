# reviewer 設計ノート

> 定義=reviewer.md / 本ファイル=保守者向けの決定の出所・load-bearing な制約。定義の再掲はしない。

## 役割と位置づけ

quality-review・quality-fix・security-review・test-quality が、観点（レーン・攻撃面・コンポーネント・横断の突き合わせ）を1つずつ割り当てて起動する汎用の読み取り専用レビュアー。観点の定義と出力項目は各 SKILL.md が持つ。

## 中核的な設計判断

### 観点別の専門エージェント10体を1体に統合する
- **決定**: 旧 quality-review-correctness / -design / -performance、security-review-injection / -access-control / -data-protection / -logic-abuse、framework-auditor、test-gap-auditor、test-quality-auditor を統合した。観点ごとのチェックリスト・重大度の目安・出力テンプレートは持たず、各スキルが観点を1行で渡す。
- **却下した代替案**: 観点別の10体を残して本文だけ縮める — 観点の説明がエージェント定義と SKILL.md に分かれて残り、10体の description が全セッションのエージェント一覧に常時載る。
- **出所**: 2026-09-25 最小構成の実験（現行モデルに対して過剰な指示・行動制限を外したときの挙動を確かめる）。旧定義とその RATIONALE は git 履歴にある。

### 【load-bearing】所見は全部返し、取捨は呼び出し元が行う
- **決定**: 「重大なものだけ」「確信があるものだけ」とは書かず、確信度と未確認の前提を添えて全部返させる。
- **防いでいる失敗**: 現行モデルは報告を絞る指示に字義どおり従い、検出そのものが減る。候補を広く拾うレビュアーと、誤検知を除いて裁定するメイン、という各スキルの二段構成（旧 security-review RATIONALE「二層分離」、旧 quality-review RATIONALE「深刻さと対応区分の分離」）の前提になる。

### 並列呼び出しの1文を入れる
- **決定**: 互いに依存しないツール呼び出しを1回の応答にまとめる1文を入れた。
- **防いでいる失敗**: エージェント定義には Claude Code の既定システムプロンプトが入らないため、次に読むものがタスクから暗黙に決まるループで1ターン1呼び出しになり、往復が増える。

## 解釈・仮定（要確認）

- **観点を1行で足りるか**: 旧定義の観点別チェックリスト（例: 旧 injection の脆弱性クラス9種）はモデルが導出できると仮定して外した。⚠️特定の観点で取りこぼしが出たら、その観点の説明だけを該当 SKILL.md に戻す。

## 改訂ログ

- 2026-09-25: 新規作成（最小構成の実験版。10体を統合）。
- 2026-10-09: test-quality が test-refactor を統合した際、旧 test-refactor-cross-analyzer（検証インベントリの横断の突き合わせ）もこのエージェントに寄せた。規則は test-quality の SKILL.md から依頼で渡す。
- 2026-10-11: test-audit を test-quality に統合した。コンポーネントごとの保護の判定は、test-quality の保護の調査として引き続きこのエージェントが担う。
- 2026-10-29: security-audit を audit プラグインへ移した。audit は同じ定義を複製した `audit:reviewer` を使う。
