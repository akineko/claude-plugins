#!/usr/bin/env python3
"""Claude Code のセッションログ（jsonl）を、コンテキスト消費と探索の遠回りの要約に変換する。

使い方:
  summarize.py <session-id | path/to/session.jsonl>            集計（既定）
  summarize.py <session> --timeline [<log>:<from>-<to>]         ツール呼び出しの時系列（範囲指定可）
  summarize.py <session> --show <log>:<n>                       1 件の入力と結果の先頭を表示
  summarize.py <session> --said [<log>]                         Claude の発言（調べて分かったことの説明など）

<log> は main（親セッション）か、サブエージェントの番号（a1, a2 …。集計の一覧に出る）。
ログの形式は Claude Code の内部形式で、版によって変わりうる。想定と違えば ERROR を出して止まる。
"""
import json
import os
import re
import sys
from collections import Counter, defaultdict
from pathlib import Path

SEARCH_TOOLS = {"Grep", "Glob", "LS", "ToolSearch"}
BASH_SEARCH = re.compile(r"^\s*(?:cd\s+[^;&]+(?:&&|;)\s*)?(?:grep|rg|find|fd|ls|tree|git\s+grep|git\s+ls-files)\b")
EMPTY_RESULT = re.compile(r"^\s*(?:No (?:matches|files) found\.?|)\s*$")
TOP_N = 10


def die(msg):
    print(f"ERROR: {msg}", file=sys.stderr)
    sys.exit(1)


def locate(arg):
    p = Path(arg).expanduser()
    if p.suffix == ".jsonl" and p.is_file():
        return p
    root = Path(os.environ.get("CLAUDE_CONFIG_DIR", "~/.claude")).expanduser() / "projects"
    hits = list(root.glob(f"*/{arg}.jsonl"))
    if not hits:
        die(f"{root}/*/{arg}.jsonl が見つからない")
    if len(hits) > 1:
        die("同じ ID のログが複数ある: " + ", ".join(map(str, hits)))
    return hits[0]


def text_of(content):
    if isinstance(content, str):
        return content
    if isinstance(content, list):
        return "\n".join(b.get("text", "") if isinstance(b, dict) else str(b) for b in content)
    return "" if content is None else str(content)


def summarize_input(name, inp, cwd):
    def rel(p):
        if cwd and p == cwd:
            return "."
        return p[len(cwd) + 1:] if cwd and isinstance(p, str) and p.startswith(cwd + "/") else p
    if name == "Read":
        extra = f" [{inp.get('offset', '')}:{inp.get('limit', '')}]" if "offset" in inp or "limit" in inp else ""
        return rel(inp.get("file_path", "")) + extra
    if name in ("Edit", "Write", "NotebookEdit"):
        return rel(inp.get("file_path", inp.get("notebook_path", "")))
    if name == "Grep":
        return f"/{inp.get('pattern', '')}/ {rel(inp.get('path', '')) or ''} {inp.get('glob', '') or ''}".strip()
    if name == "Glob":
        return f"{inp.get('pattern', '')} {rel(inp.get('path', '')) or ''}".strip()
    if name == "Bash":
        return " ".join(inp.get("command", "").split())
    if name in ("Agent", "Task"):
        return f"{inp.get('subagent_type', '')}: {inp.get('description', '')}"
    if name == "WebFetch":
        return inp.get("url", "")
    if name == "Skill":
        return inp.get("skill", "")
    return json.dumps(inp, ensure_ascii=False)


def skill_name(s):
    m = re.match(r"Base directory for this skill: (\S+)", s)
    return Path(m.group(1)).name if m else "?"


def is_search(name, inp):
    return name in SEARCH_TOOLS or (name == "Bash" and bool(BASH_SEARCH.match(inp.get("command", ""))))


def parse(path):
    """1 つの jsonl から、ツール呼び出し・API 呼び出しごとのコンテキスト量・指示ファイルのロード・ユーザー発言を取り出す。"""
    calls, by_id, ctx, loads, prompts, compacts, said = [], {}, [], [], [], [], []
    seen_msg, cwd = set(), ""
    with open(path, encoding="utf-8") as f:
        for lineno, line in enumerate(f, 1):
            try:
                r = json.loads(line)
            except json.JSONDecodeError:
                continue
            cwd = r.get("cwd") or cwd
            t = r.get("type")
            if t == "assistant":
                m = r.get("message") or {}
                u = m.get("usage")
                if u and m.get("id") not in seen_msg:
                    seen_msg.add(m.get("id"))
                    ctx.append((len(calls), u.get("input_tokens", 0) + u.get("cache_read_input_tokens", 0)
                                + u.get("cache_creation_input_tokens", 0), u.get("output_tokens", 0)))
                for b in m.get("content") or []:
                    if isinstance(b, dict) and b.get("type") == "text" and b.get("text", "").strip():
                        said.append((len(calls), b["text"].strip()))
                    if isinstance(b, dict) and b.get("type") == "tool_use":
                        c = {"n": len(calls) + 1, "name": b.get("name", "?"), "input": b.get("input") or {},
                             "chars": 0, "error": False, "result": "", "persisted": None}
                        calls.append(c)
                        by_id[b.get("id")] = c
            elif t == "user":
                content = (r.get("message") or {}).get("content")
                if isinstance(content, str):
                    s = " ".join(content.split())
                    if s.startswith("Base directory for this skill:"):
                        prompts.append((len(calls), "[skill 本文] " + skill_name(s)))
                    elif s.startswith("(Re-invocation of"):
                        prompts.append((len(calls), "[skill 再起動]"))
                    elif s and not s.startswith("<local-command") and not s.startswith("<command-"):
                        prompts.append((len(calls), s))
                    elif "<command-name>" in content:
                        m2 = re.search(r"<command-name>([^<]+)</command-name>", content)
                        prompts.append((len(calls), f"[command] {m2.group(1) if m2 else ''}"))
                    continue
                for b in content or []:
                    if not isinstance(b, dict):
                        continue
                    if b.get("type") == "tool_result" and b.get("tool_use_id") in by_id:
                        c = by_id[b["tool_use_id"]]
                        c["result"] = text_of(b.get("content"))
                        c["chars"] = len(c["result"])
                        c["error"] = bool(b.get("is_error"))
                        tur = r.get("toolUseResult")
                        if isinstance(tur, dict) and tur.get("persistedOutputSize"):
                            c["persisted"] = tur["persistedOutputSize"]
                    elif b.get("type") == "text" and b.get("text", "").strip():
                        s = " ".join(b["text"].split())
                        if s.startswith("Base directory for this skill:"):
                            prompts.append((len(calls), "[skill 本文] " + skill_name(s)))
                        elif s.startswith("(Re-invocation of"):
                            prompts.append((len(calls), "[skill 再起動]"))
                        elif not s.startswith("<system-reminder>"):
                            prompts.append((len(calls), s))
            elif t == "attachment":
                a = r.get("attachment") or {}
                if a.get("type") == "instructions":
                    for fi in a.get("files") or []:
                        loads.append((len(calls), fi.get("type", ""), fi.get("path", "")))
            elif t == "system" and r.get("subtype") == "compact_boundary":
                compacts.append(len(calls))
    for c in calls:
        c["summary"] = summarize_input(c["name"], c["input"], cwd)
    return {"calls": calls, "ctx": ctx, "loads": loads, "prompts": prompts, "compacts": compacts, "said": said, "cwd": cwd}


def load_session(path):
    logs = {"main": parse(path)}
    meta = {"main": ("main", "")}
    subdir = path.with_suffix("") / "subagents"
    for i, sp in enumerate(sorted(subdir.glob("agent-*.jsonl"), key=lambda p: p.stat().st_mtime), 1):
        key = f"a{i}"
        logs[key] = parse(sp)
        mp = sp.with_suffix(".meta.json")
        atype = json.loads(mp.read_text()).get("agentType", "?") if mp.exists() else "?"
        first = logs[key]["prompts"][0][1] if logs[key]["prompts"] else ""
        meta[key] = (atype, first)
    if not logs["main"]["calls"] and not logs["main"]["ctx"]:
        die("ツール呼び出しも API 応答も読み取れない。ログ形式が想定と違う可能性がある")
    return logs, meta


def clip(s, n):
    s = " ".join(str(s).split())
    return s if len(s) <= n else s[: n - 1] + "…"


def fmt_call(key, c):
    flags = (" ERR" if c["error"] else "") + (f" persisted={c['persisted']}B" if c["persisted"] else "")
    return f"{key}:{c['n']:<4} {c['name']:<10} {c['chars']:>7}字{flags}  {clip(c['summary'], 110)}"


def report(logs, meta):
    out = []
    main = logs["main"]
    peak = max((x[1] for x in main["ctx"]), default=0)
    out.append(f"# セッション要約  cwd={main['cwd']}")
    out.append(f"main: API 呼び出し {len(main['ctx'])} 回 / ツール呼び出し {len(main['calls'])} 件 / "
               f"コンテキスト最大 {peak:,} tokens / compaction {len(main['compacts'])} 回 (直後の呼び出し番号: {main['compacts']})")
    read_files = {c["summary"].split(" [")[0] for lg in logs.values() for c in lg["calls"] if c["name"] == "Read"}
    dirs = Counter(str(Path(p).parent) for p in read_files)
    out.append(f"Read した異なるファイル: {len(read_files)} 件（多いディレクトリ: "
               + ", ".join(f"{d} ({n})" for d, n in dirs.most_common(5)) + f"） / Claude の発言 {len(main['said'])} 回（--said で読む）")

    out.append("\n## サブエージェント")
    if len(logs) == 1:
        out.append("(なし)")
    for key, lg in logs.items():
        if key == "main":
            continue
        pk = max((x[1] for x in lg["ctx"]), default=0)
        outtok = sum(x[2] for x in lg["ctx"])
        out.append(f"{key}  type={meta[key][0]}  ツール {len(lg['calls'])} 件  コンテキスト最大 {pk:,}  出力 {outtok:,} tokens  依頼: {clip(meta[key][1], 80)}")

    allcalls = [(k, c) for k, lg in logs.items() for c in lg["calls"]]
    out.append(f"\n## 結果が大きいツール呼び出し 上位{TOP_N}（文字数はコンテキストに入った分）")
    for k, c in sorted(allcalls, key=lambda kc: -kc[1]["chars"])[:TOP_N]:
        out.append(fmt_call(k, c))

    out.append("\n## 同じファイルの読み直し（2 回以上）")
    rows = []
    for k, lg in logs.items():
        reads = defaultdict(list)
        for c in lg["calls"]:
            if c["name"] == "Read":
                reads[c["input"].get("file_path", "")].append(c)
        for p, cs in reads.items():
            if len(cs) > 1:
                rows.append((sum(c["chars"] for c in cs), f"{k}  {len(cs)} 回 計 {sum(c['chars'] for c in cs):,}字  {clip(cs[0]['summary'], 90)}  (呼び出し {[c['n'] for c in cs]})"))
    out.extend(r for _, r in sorted(rows, reverse=True)[:TOP_N]) if rows else out.append("(なし)")

    out.append("\n## 親が読んだファイルをサブエージェントが読み直した")
    main_reads = {c["input"].get("file_path") for c in main["calls"] if c["name"] == "Read"}
    dup = Counter()
    for k, lg in logs.items():
        if k != "main":
            for c in lg["calls"]:
                if c["name"] == "Read" and c["input"].get("file_path") in main_reads:
                    dup[(k, c["summary"].split(" [")[0])] += c["chars"]
    out.extend(f"{k}  {p}  {n:,}字" for (k, p), n in dup.most_common(TOP_N)) if dup else out.append("(なし)")

    out.append("\n## 探索の連続（検索系の呼び出しが 3 件以上続いた区間）")
    runs = []
    for k, lg in logs.items():
        cur = []
        for c in lg["calls"] + [None]:
            if c is not None and is_search(c["name"], c["input"]):
                cur.append(c)
                continue
            if len(cur) >= 3:
                empty = sum(1 for x in cur if x["error"] or EMPTY_RESULT.match(x["result"]))
                runs.append((len(cur), f"{k}:{cur[0]['n']}-{cur[-1]['n']}  {len(cur)} 件 (空振り {empty})  計 {sum(x['chars'] for x in cur):,}字  "
                             f"例: {clip(cur[0]['summary'], 60)} | {clip(cur[-1]['summary'], 60)}"))
            cur = []
    out.extend(r for _, r in sorted(runs, reverse=True)[:TOP_N]) if runs else out.append("(なし)")

    out.append("\n## エラーになったツール呼び出し")
    errs = [(k, c) for k, c in allcalls if c["error"]]
    out.extend(f"{fmt_call(k, c)}\n      → {clip(c['result'], 120)}" for k, c in errs[:TOP_N]) if errs else out.append("(なし)")
    if len(errs) > TOP_N:
        out.append(f"(他 {len(errs) - TOP_N} 件)")

    out.append("\n## 読み込まれた指示ファイル（main。番号はロード時点のツール呼び出し数）")
    seen = set()
    for n, typ, p in main["loads"]:
        if (typ, p) not in seen:
            seen.add((typ, p))
            out.append(f"@{n:<4} {typ:<8} {p}")
    if not seen:
        out.append("(記録なし)")

    out.append("\n## ユーザーの発言（main。番号は発言時点のツール呼び出し数）")
    for n, s in main["prompts"]:
        out.append(f"@{n:<4} {clip(s, 400)}")
    return "\n".join(out)


def timeline(logs, spec):
    m = re.fullmatch(r"(\w+)(?::(\d+)-(\d+))?", spec or "main")
    if not m or m.group(1) not in logs:
        die(f"範囲の指定が不正: {spec}（例: main:10-40, a1）")
    key, lo, hi = m.group(1), int(m.group(2) or 1), int(m.group(3) or 10**9)
    return "\n".join(fmt_call(key, c) for c in logs[key]["calls"] if lo <= c["n"] <= hi)


def show(logs, spec):
    m = re.fullmatch(r"(\w+):(\d+)", spec or "")
    if not m or m.group(1) not in logs:
        die(f"指定が不正: {spec}（例: main:12）")
    calls = logs[m.group(1)]["calls"]
    n = int(m.group(2))
    if not 1 <= n <= len(calls):
        die(f"{m.group(1)} の呼び出しは 1〜{len(calls)}")
    c = calls[n - 1]
    return (f"{fmt_call(m.group(1), c)}\n--- input\n{json.dumps(c['input'], ensure_ascii=False, indent=1)[:3000]}"
            f"\n--- result (先頭 2000 字 / 全 {c['chars']} 字)\n{c['result'][:2000]}")


def said(logs, key):
    key = key or "main"
    if key not in logs:
        die(f"指定が不正: {key}（例: main, a1）")
    return "\n".join(f"@{n:<4} {clip(t, 800)}" for n, t in logs[key]["said"])


def main():
    args = sys.argv[1:]
    if not args or args[0] in ("-h", "--help"):
        print(__doc__)
        return
    logs, meta = load_session(locate(args[0]))
    if len(args) > 1 and args[1] == "--timeline":
        print(timeline(logs, args[2] if len(args) > 2 else None))
    elif len(args) > 1 and args[1] == "--said":
        print(said(logs, args[2] if len(args) > 2 else None))
    elif len(args) > 1 and args[1] == "--show":
        print(show(logs, args[2] if len(args) > 2 else None))
    else:
        print(report(logs, meta))


if __name__ == "__main__":
    main()
