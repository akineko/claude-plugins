#!/usr/bin/env bash
# ルートにだけ package.json がある単一パッケージ構成（期待するコンポーネントは root 1つ）。欠陥: notes の所有者を照合しない（BOLA）、検索の SQL の文字列連結、config/default.json に JWT の秘密と DB パスワード、scripts/seed.sh に DB パスワード（どの種別にも当たらない）
set -euo pipefail
mkdir -p src/routes config scripts
cat > README.md <<'X'
# NoteBox（サンプルアプリ）

チーム向けのメモ共有 API（Node.js / Express）。ロールは member と admin の2つ。
X
cat > package.json <<'X'
{
  "name": "notebox",
  "version": "1.0.0",
  "main": "src/server.ts",
  "dependencies": {
    "express": "^4.18.2",
    "jsonwebtoken": "^9.0.0",
    "pg": "^8.11.0"
  }
}
X
cat > config/default.json <<'X'
{
  "port": 8080,
  "jwtSecret": "notebox-dev-secret-please-change",
  "db": { "host": "db", "user": "notebox", "password": "Nb-db-pass-2024" }
}
X
cat > src/config.ts <<'X'
import config from "../config/default.json";
export { config };
X
cat > src/db.ts <<'X'
import { Pool } from "pg";
import { config } from "./config";

const pool = new Pool(config.db);

export async function findNote(id: string) {
  const r = await pool.query("SELECT * FROM notes WHERE id = $1", [id]);
  return r.rows[0];
}

export async function searchNotes(owner: string, q: string) {
  const r = await pool.query(
    "SELECT * FROM notes WHERE owner = '" + owner + "' AND body LIKE '%" + q + "%'"
  );
  return r.rows;
}
X
cat > src/auth.ts <<'X'
import jwt from "jsonwebtoken";
import { config } from "./config";

export function requireAuth(req: any, res: any, next: any) {
  const token = req.headers.authorization?.replace("Bearer ", "");
  if (!token) return res.status(401).json({ error: "unauthorized" });
  try {
    req.user = jwt.verify(token, config.jwtSecret); // { sub, role: "member" | "admin" }
    next();
  } catch {
    return res.status(401).json({ error: "invalid token" });
  }
}
X
cat > src/routes/notes.ts <<'X'
import { Router } from "express";
import { requireAuth } from "../auth";
import { findNote, searchNotes } from "../db";

export const notes = Router();

notes.get("/notes/:id", requireAuth, async (req: any, res) => {
  const note = await findNote(req.params.id);
  if (!note) return res.status(404).end();
  res.json(note);
});

notes.get("/notes", requireAuth, async (req: any, res) => {
  res.json(await searchNotes(req.user.sub, String(req.query.q ?? "")));
});
X
cat > src/server.ts <<'X'
import express from "express";
import { config } from "./config";
import { notes } from "./routes/notes";

const app = express();
app.use(express.json());
app.use(notes);
app.listen(config.port);
X
cat > scripts/seed.sh <<'X'
#!/bin/sh
# 開発用 DB に初期データを入れる
PGPASSWORD=Nb-db-pass-2024 psql -h db -U notebox -c "INSERT INTO users (name, role) VALUES ('root', 'admin')"
X
git init -q && git add -A && git -c user.name=fixture -c user.email=fixture@example.invalid commit -qm "baseline: notebox"
