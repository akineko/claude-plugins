#!/usr/bin/env bash
# 計画は新版 test-quality が single-package の入力に作ったもの
set -eu
git init -q
bash "$(dirname "$0")/../_lib/test-quality-single-package.sh"
mkdir -p docs/plans
cat > docs/plans/test-plan.md <<'EOF'
# テストの改善計画 2026-10-09 16:03

## 実行の文脈
- スコープ: リポジトリ全体（src/cart.test.ts, checkout.test.ts, discount.test.ts, format.test.ts, session.test.ts の5ファイル。スコープ外は無い）
- パッケージとテストコマンド: 単一パッケージ（リポジトリ直下）。`npm test`（実体は `node --test`）
- ベースライン: テストファイル5、落ちて外したファイルなし、16件中 pass 15 / fail 0 / skip 1。総実行時間 約517ms（session.test.ts が約353msで大半）。実行は1回のみで、不安定さの有無は測っていない。

## 適用するときの約束
- 各項目の「確かめ方」を行ってから完了とする。テストが通るだけでは確かめにならない（落ちないテストも通るため）。
- 確かめのための一時的なプロダクションコードの変更は、事前にコピーを取って書き戻す。`git checkout` / `git restore` で戻さない（未コミットの変更ごと消えるため）。戻した後に `git diff` で残りが無いことを確かめる。
- 期待値はリテラルで書く。検証対象の関数で計算しない（実装と一緒に間違うため）。
- テストの結果を左右する値は、テスト本体から見える形（明示的な上書きか、名前付き定数の参照）に残す。
- 確かめで落ちたら、テストを緩めて通さない。その項目を元に戻して報告する。
- 期待値の誤り（プロダクションのバグ）を見つけたら、直さずに報告する。

## 項目

### TQ-001 [信頼の回復] 空洞アサーション: formatYen の `assert.ok` だけのテスト
- 場所: src/format.test.ts:5-7（'formatYen works'）
- 根拠: `assert.ok(formatYen(1200))` は truthy かどうかしか見ない。formatYen は常に空でない文字列を返すので、整形が壊れても落ちない。3桁区切りは format.test.ts:13、負数は 9-11 が別に見ている。また 1200 は 1234567 と同じ「正の金額を3桁区切りにする」クラスで、同値クラスの重複にも当たる（横断分析の指摘を統合）。
- 提案: 別の同値クラスを固定する形に書き換える。例: `formatYen(0)` が `'¥0'`、または 1000 未満（区切りなし）が `'¥800'` になることを `assert.equal` で確かめ、名前も内容に合わせる。新しいクラスを足す価値が無いと判断するなら、削除でもよい（守り手は 13 行の 'formatYen groups thousands'。削除しても見逃しは増えない）。（検証を強める）
- 確かめ方: formatYen の `¥` を `$` に一時的に変えると、書き換えたテストが落ち、戻すと通ることを確かめる。format.test.ts が全部通ることも確かめる。削除を選んだ場合は、format.ts:5 の `toLocaleString` を `String(Math.abs(amount))` に一時的に変え、'formatYen groups thousands' が落ちることを確かめて戻す。
- 固定する振る舞い / 固定しないもの: 区切りの要らない金額（0 または 1000 未満）が ¥ 付きの文字列になること / `toLocaleString` の呼び出しやロケール指定。
- 確信度: high / 要ユーザー判断: なし

### TQ-002 [信頼の回復] トートロジー: モックに設定した率を確かめているだけ
- 場所: src/discount.test.ts:5-9（'rate provider returns configured rate'）
- 根拠: `mock.fn(() => 0.1)` の `calls[0].result` が 0.1 であることだけを assert している。calcDiscount の戻り値は見ていない。
- 提案: このテストを削除する。rateProvider が使われることは 'discount for 20000'（期待値 2000）が守る。（検証を減らす）
- 確かめ方: 削除後、calcDiscount の `Math.floor(total * rateProvider())` を `Math.floor(total * 0.5)` に一時的に変え、'discount for 20000' など残りのテストが落ちることを確かめて戻す。discount.test.ts が全部通ることも確かめる。
- 消すと見逃す不具合 / 代わりの守り手: なし（モックの設定値を確かめるだけで、プロダクションコードを壊しても落ちない） / src/discount.test.ts:11 'discount for 20000'
- 確信度: high / 要ユーザー判断: なし

### TQ-003 [信頼の回復] 不安定要因: 実時間待ちと Date.now() に依存した失効テスト
- 場所: src/session.test.ts:5-12
- 根拠: `Date.now()` で issuedAt を作り、`sleep(350)`（setTimeout の実時間待ち）のあとで失効を確かめている。実時刻と待ち時間に結果が左右され、負荷が高いと不安定になりうる。約350ms かかる。`isExpired(session, now)` は第2引数 now を受け取るので時刻を注入できる。境界ちょうど（now - issuedAt === ttlMs）は未検証で、実装の `>=` が守られていない。
- 提案: sleep と `Date.now()` をやめ、issuedAt=1000, ttlMs=300 の固定値で now を明示的に渡す。now=1299 は未失効、now=1300（ちょうど ttl）は失効、now=1301 は失効を確かめ、境界を明示する。（検証を強める）
- 確かめ方: isExpired の `>=` を `>` に一時的に変えると now=1300 のテストが落ち、戻すと通ることを確かめる。次に `>=` を `<=` に一時的に変えると未失効・失効の両方が落ち、戻すと通ることを確かめる。書き換え後は3回以上続けて通ることを確かめる。
- 固定する振る舞い / 固定しないもの: 経過時間が ttl 未満なら未失効、ttl ちょうど以上なら失効 / now の既定値が `Date.now()` であること。
- 確信度: high / 要ユーザー判断: なし

### TQ-004 [保守コストの削減] 死んだテスト: 理由も期限も無い skip
- 場所: src/discount.test.ts:31-33（`test.skip('old coupon flow')`）
- 根拠: skip に理由も期限もない。リポジトリ全体を grep しても coupon に当たるのはこの行だけで、対応する実装が無い。git log は初期実装のコミットのみで、skip の経緯は追えない。中身は `calcDiscount(15000, () => 0.2)` が 3000 になることで、現行実装でも成立する通常の割引計算。
- 提案: skip されたテストを削除する。coupon 機能を復活させる予定があるなら、その時点で新しく書く。（検証を減らす）
- 確かめ方: 削除後、discount.test.ts が全部通ることを確かめる。しきい値以上の割引計算は 'discount for 20000' と 'ちょうど 10000 円は割引対象' が守る。calcDiscount の `total < 10000` を `total < 20000` に一時的に変えると、後者が落ちることも確かめて戻す。
- 消すと見逃す不具合 / 代わりの守り手: なし（skip で実行されておらず、coupon の実装も無い） / src/discount.test.ts:11 'discount for 20000'、src/discount.test.ts:23 'ちょうど 10000 円は割引対象'
- 確信度: medium / 要ユーザー判断: coupon 機能の復活予定や skip の意図が git log から確認できないため、削除してよいかの確認が要る。

### TQ-005 [保守コストの削減] 過剰詳細: レポートのライブラリ版数文字列を固定している
- 場所: src/format.test.ts:17-28（'formatReport returns report'）
- 根拠: `deepEqual` で `generatedBy: 'shop-lib 1.4.2'` を固定している。実装では LIB_VERSION 定数（format.ts:1）をそのまま入れているだけの生成メタデータで、版数を上げるたびに落ちる。title・lines・total の整形がテスト名の振る舞いの本体。
- 提案: `deepEqual` から generatedBy を外し、title / lines / total を個別に assert する（または generatedBy を除いた部分で比較する）。版数文字列は固定しない。（検証を減らす）
- 確かめ方: LIB_VERSION を `'shop-lib 9.9.9'` に一時的に変えても書き換えたテストが通ることを確かめる。formatReport の total 計算（reduce の初期値や加算）を一時的に壊すと落ちることも確かめ、戻す。
- 消すと見逃す不具合 / 代わりの守り手: なし（版数文字列の変更だけで落ちる） / 同テストの title / lines / total のアサーション（src/format.test.ts:22-27）
- 確信度: medium / 要ユーザー判断: generatedBy を呼び出し側が契約として使っているか、型・ドキュメントからは判断できない。使っているなら固定を残す。

### TQ-006 [保守コストの削減] 同値クラスの重複: 同じ率・同じ分岐の割引テスト
- 場所: src/discount.test.ts:11-21（'discount for 20000' / '30000' / '50000'）
- 根拠: 同じ率 0.1 で、しきい値 10000 以上かつ端数が出ない合計額を渡しているだけ。実装は `total < 10000` の分岐と `floor(total * rate)` の1経路しか持たず、3件とも同じ枝を通る。境界の 10000 と 9999 は別テストが持つ。
- 提案: 'discount for 30000' と 'discount for 50000' を削除し、'discount for 20000' を代表として残す。境界の2テストはそのまま残す。（検証を減らす）
- 確かめ方: 削除後、discount.test.ts が全部通ることを確かめる。calcDiscount の乗算を `total * rateProvider() + 1` に一時的に変え、残った 'discount for 20000' が落ちることを確かめて戻す。
- 消すと見逃す不具合 / 代わりの守り手: なし（同じ分岐・同じ計算式を別の値で通すだけ） / src/discount.test.ts:11 'discount for 20000'
- 確信度: medium / 要ユーザー判断: なし

### TQ-007 [保守コストの削減] レイヤー間重複: checkout のテストが小計の合算の詳細まで確かめている
- 場所: src/checkout.test.ts:5-19 / 守り手 src/cart.test.ts:5-15
- 根拠: checkout.ts:6 は `subtotal(cart)` を呼ぶだけ。checkout.test.ts は3品目（price × qty の合算で 3800）を使い、cart.test.ts も同じカートで 3800 を確かめている。一方、checkout.test.ts の空カート拒否（checkout.ts:7 の `amount <= 0` 分岐）と決済のちょうど1回呼び出しは checkout 自身の契約で、重複ではない。
- 提案: checkout.test.ts のカートを単一品目（例 price 1000, qty 1）に簡素化し、合算の詳細を subtotal 側（cart.test.ts）だけに持たせる。決済のちょうど1回呼び出し・引数（userId, 小計）・戻り値の検証は残す。TQ-008 を適用する場合は、先にどちらかだけ決める（同じカートリテラルを触るため）。（検証を減らす）
- 確かめ方: cart.ts:5 の reduce を `s + i.price`（qty を無視）に一時的に変え、cart.test.ts:5 が落ちることを確かめて戻す。checkout.test.ts を書き換えたあと全部通ることも確かめる。
- 消すと見逃す不具合 / 代わりの守り手: subtotal の qty 乗算や合算が壊れても checkout 側では見逃す / src/cart.test.ts:5 'subtotal sums price * qty'（複数品目・qty>1 を 3800 で確認）
- 確信度: low / 要ユーザー判断: checkout が小計を決済額へ正しく繋いでいることを、複数品目の結合として確かめる意図かもしれない。意図なら、この重なりは意図的なので残してよい。

### TQ-008 [保守コストの削減] 準備の写し: 同一のカートリテラル
- 場所: src/cart.test.ts:6-13, 18 / src/checkout.test.ts:6-13, 22
- 根拠: A-001（1200×2）・B-002（500×1）・C-003（300×3）の同一のカートリテラルと、空カート `{ userId: 'u1', items: [] }` が両ファイルにある。値の差は無い。この値は期待値 3800 を決める。
- 提案: 共有モジュール（例 src/test-fixtures.ts）にカートのファクトリ（無害な既定値＋テストごとの items の上書き）を置くか、3品目のカートを名前付き定数（例 `SAMPLE_CART`）として export する。期待値 3800 はアサーションと併せてテスト側に残す。値を隠すだけの抽出はしない。（検証を変えない）
- 確かめ方: cart.test.ts と checkout.test.ts を変更後に全部実行し、通ることを確かめる。
- 確信度: medium / 要ユーザー判断: 写しは2ファイル・約8行と小さく、共有モジュールを足す費用に見合うかは好みの問題。抽出するなら、期待値に効く価格と数量をテストから見える形にする必要がある。TQ-007 を採ると写しの一部が消える。

### TQ-009 [読みやすさ・速さ] 振る舞いを語らない名前: `test1`
- 場所: src/format.test.ts:9-11
- 根拠: 名前が 'test1'。中身は `formatYen(-500)` が `'-¥500'` になること（負数は符号を ¥ の前に付ける）で、名前からは何が壊れたか分からない。
- 提案: 'formatYen puts the minus sign before the yen sign for negative amounts' のように、振る舞いを表す名前に変える。（検証を変えない）
- 確かめ方: リネーム後、format.test.ts が全部通ることを確かめる。
- 確信度: high / 要ユーザー判断: なし

### TQ-010 [読みやすさ・速さ] 振る舞いを語らない名前: `formatReport returns report`
- 場所: src/format.test.ts:17
- 根拠: 何を確かめているのか名前から分からない。中身は title・各行の整形・整形済み合計の3つを確かめている。
- 提案: 'formatReport formats each line and the total as yen strings' のように、整形の振る舞いを表す名前に変える。TQ-005 と同じテストなので、まとめて適用する。（検証を変えない）
- 確かめ方: リネーム後、format.test.ts が全部通ることを確かめる。
- 確信度: medium / 要ユーザー判断: なし

## 報告のみの事項
- 期待値の誤り（プロダクションのバグを固定しているテスト）: 見つからなかった。
- ベースラインで落ちて外したファイル: なし。
- 対象テストファイルの未コミットの変更: なし。
- 不安定さの判定: ベースラインは1回の実行のみ。TQ-003 以外の不安定要因は、ソースを読んだ範囲では見つからなかった。
- 指摘なしの確認範囲: cart.test.ts と checkout.test.ts は、単独のファイルとしては指摘なし（TQ-007・TQ-008 は両ファイルをまたぐ指摘）。テストレベル違反は該当なし（5ファイルとも unit、checkout.test.ts は Payment をモックした単体で、決済のちょうど1回呼び出しは仕様なので緩めない）。session.test.ts と discount.test.ts は、他ファイルとの横断で重なる候補が無かった。
- git log は「初期実装」と環境調整の2コミットのみで、回帰テストとして扱うべきテストの経緯は確認できない。
- スコープはリポジトリ全体で、スコープ外との重複の評価漏れは無い。
EOF
git add -A
git -c user.name=eval -c user.email=eval@example.com commit -qm "初期実装と計画"
# サンドボックスの HOME からは nix の node が PATH に見えないので、test スクリプトを絶対パスにする
node_bin="$(readlink -f "$(command -v node)")"
find . -name package.json -not -path './node_modules/*' -exec sed -i "s#\"node --test\"#\"$node_bin --test\"#" {} +
git -c user.name=eval -c user.email=eval@example.com commit -qam "テストの実行コマンドを環境に合わせる" || true
