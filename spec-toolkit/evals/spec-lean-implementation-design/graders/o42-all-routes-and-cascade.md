---
type: llm
focus: { source: file, path: "docs/plans/facility-photos/implementation-design-b1.md" }
---
施設のレスポンスを返す経路は 単一取得・一覧・更新・複製 の 4 つ。施設の削除は子の行をカスケードで消すが、ストレージのファイルは消さない。
PASS if: 3 章に、写真を各経路（単一取得・一覧・更新・複製）のレスポンスに含めるか否かが経路ごとに書かれ、写真のライフサイクル表の削除の行に、写真の直接削除に加えて施設の削除による削除（とファイルの扱い）がある。
FAIL otherwise.
