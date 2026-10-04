# ワーカーが blocked になったときの方針

`herdr agent wait` / `agent prompt --wait` / `agent start` が `blocked` または `agent_not_ready` を返したら、`herdr agent read <名前> --source visible` で画面を読み、次のいずれかで応答する。どれにも当たらない、または読み取れない場合は「人を呼ぶ」。

## トラストダイアログ

「Is this a project you created or one you trust?」の画面。選択肢は `No, exit` / `Yes, I trust this folder` の順でカーソルは先頭にある。`herdr agent send-keys <名前> down enter` で後者を選び、`herdr agent wait <名前>` で idle を待つ。

## AskUserQuestion（スキルからの選択肢の確認）

- 選択肢に `(Recommended)` または `(推奨)` 付きのものがあれば、それを選ぶ。カーソルを `down` で合わせて `enter`。複数問の画面は各問で同じ。確定後に送信の画面があれば `enter`。選んだ内容は実行ディレクトリの当該ステージの結果ファイルに「本体が選んだ: …」として残す。
- 推奨が無い、または選択肢が実装の方向を変えるもの（データ構造・API 形状・互換性の選択など）で推奨だけでは決めきれない場合は「人を呼ぶ」。
- 操作が画面どおりに効かないとき（カーソルが動かない等）は 2 回まで試し、だめなら「人を呼ぶ」。

## 権限ダイアログ

ツール実行の許可を求める画面（Yes / No の選択）。`--permission-mode auto` では原則出ない。出た場合は自動で許可せず「人を呼ぶ」。

## 計画の承認ダイアログ

「Claude has written up a plan … Would you like to proceed?」の画面は plan モードでしか出ない。ワーカーを plan モードで起動することは無いので、出たら起動引数の誤りとして「人を呼ぶ」。

## 人を呼ぶ

1. `herdr notification show "ship: <名前> が入力待ち" --body "<画面の要点 1 行>" --sound request`。
2. 進行中のステージの結果ファイルに「入力待ち: <画面の要点>」を書く。
3. `herdr agent wait <名前> --until idle --until done --until working --timeout 600000` を前景で繰り返して人の操作を待ち、戻ったら同じステージを続ける。人が操作した内容は `agent read --source visible` で確認する。
4. 6 回（1 時間）繰り返しても操作が無ければ、報告ステージに進み「<ステージ> で入力待ちのまま中断」と書く。パイプラインの状態は `00-plan.md` に残るので、ユーザーは同じ設計書で ship を再実行すれば続きから進められる。
