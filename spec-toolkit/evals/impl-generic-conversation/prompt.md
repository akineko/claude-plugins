---
max_turns: 150
timeout_seconds: 2400
allowed_tools: [Read, Glob, Grep, Skill, Bash, Write, Edit, Agent]
---

/spec-toolkit:implementation 下に貼った会話で合意した設計を実装してください。計画ファイルは docs/plans/note-search-implementation.md に置いてください。作業は無人で進むので、確認が必要な場面では推奨案を自分で選んで進め、選んだ内容と理由は完了報告に書いてください。

---- ここまでの会話 ----

ユーザー: 施設のメモを本文で検索できるようにしたい。

アシスタント: src/domain/note.js に searchNotes(facilityId, query) を足し、本文に query を含むメモを返す形はどうでしょう。大文字と小文字は区別しない部分一致にします。非公開のメモは含めますか。

ユーザー: 公開のメモだけでいい。query が空文字なら空の配列を返して。HTTP のルートは今回は要らない。施設が無ければ既存と同じく FacilityNotFound で。

アシスタント: 了解です。その内容で進めます。
