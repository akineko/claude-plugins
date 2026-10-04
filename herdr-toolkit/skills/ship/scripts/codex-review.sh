#!/usr/bin/env bash
# ship: Codex の組み込みレビューをベースブランチとの差分に対して実行し、結果を Markdown で保存する。
# herdr のペインで `herdr pane run` から呼ばれ、最後に番兵行 SHIP_CODEX_DONE を出す。
# Usage: codex-review.sh <base-ref> <out-file>

if [ $# -ne 2 ]; then
  echo "Usage: codex-review.sh <base-ref> <out-file>" >&2
  echo "SHIP_CODEX_DONE failed usage"
  exit 2
fi

base="$1"
out="$2"
jsonl="${out%.md}.jsonl"
err="${out%.md}.err"

mkdir -p "$(dirname "$out")"

codex exec review --json --base "$base" > "$jsonl" 2> "$err"
status=$?

# 最後の agent_message がレビュー本文。終了コードは成功時でも 1 になることがあるので本文の有無で判定する。
text=$(jq -r 'select(.type == "item.completed" and .item.type == "agent_message") | .item.text' "$jsonl" 2>/dev/null)

if [ -n "$text" ]; then
  {
    echo "# Codex review (base: $base)"
    echo
    printf '%s\n' "$text"
  } > "$out"
  echo "SHIP_CODEX_DONE ok $out"
else
  {
    echo "# Codex review failed (base: $base, exit: $status)"
    echo
    tail -n 20 "$err"
  } > "$out"
  echo "SHIP_CODEX_DONE failed $out"
fi
