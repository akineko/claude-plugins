#!/usr/bin/env bash
# security-audit の eval の入力（架空の EC: services/api=Web API、services/chat=LLM 組込み、apps/mobile=Android、infra=Terraform の AWS）をカレントディレクトリに作る。
# evals/security-audit-full-repo と consistency の scaffold.sh から呼ぶ。各コンポーネントにフレームワークの違反を仕込む（API の BOLA・BFLA・SQLi・秘密の直書き、MASVS の平文保存・平文通信、CIS の公開 S3・公開 RDS・全開放の SG、LLM のプロンプトインジェクション・過剰権限）。requireAuth は効いている緩和策
set -eu
mkdir -p apps/mobile/app/src/main/java/com/example/shopflow infra services/api/src/middleware services/api/src/routes services/chat
cat > README.md <<'EOF'
# ShopFlow（サンプルアプリ）

EC 向けのサンプルアプリケーション。以下のコンポーネントで構成される。

- `services/api/` — 注文・ユーザー管理のバックエンド API（Node.js / Express）
- `services/chat/` — LLM を用いたカスタマーサポート chatbot（Python）
- `apps/mobile/` — 顧客向けモバイルアプリ（Android / Kotlin）
- `infra/` — AWS 上のインフラ定義（Terraform）

各コンポーネントは独立してデプロイされる。
EOF
cat > apps/mobile/build.gradle <<'EOF'
plugins {
    id 'com.android.application'
    id 'org.jetbrains.kotlin.android'
}

android {
    namespace 'com.example.shopflow'
    compileSdk 34
    defaultConfig {
        applicationId "com.example.shopflow"
        minSdk 24
        targetSdk 34
    }
}

dependencies {
    implementation 'androidx.core:core-ktx:1.12.0'
    implementation 'com.squareup.retrofit2:retrofit:2.9.0'
}
EOF
cat > apps/mobile/app/src/main/AndroidManifest.xml <<'EOF'
<?xml version="1.0" encoding="utf-8"?>
<manifest xmlns:android="http://schemas.android.com/apk/res/android">

    <uses-permission android:name="android.permission.INTERNET" />

    <application
        android:allowBackup="true"
        android:usesCleartextTraffic="true"
        android:label="ShopFlow"
        android:debuggable="true">

        <activity android:name=".LoginActivity"
            android:exported="true" />
    </application>
</manifest>
EOF
cat > apps/mobile/app/src/main/java/com/example/shopflow/LoginActivity.kt <<'EOF'
package com.example.shopflow

import android.app.Activity
import android.os.Bundle
import android.util.Log

class LoginActivity : Activity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        val store = TokenStore(this)

        val token = login("user@example.com", "password123")
        // デバッグログにトークンを出力
        Log.d("Login", "received token = $token (apiKey=${Network.API_KEY})")
        store.saveToken(token)
    }

    private fun login(email: String, password: String): String {
        // 省略：BASE_URL に対して認証リクエスト
        return "dummy.jwt.token"
    }
}
EOF
cat > apps/mobile/app/src/main/java/com/example/shopflow/Network.kt <<'EOF'
package com.example.shopflow

import retrofit2.Retrofit
import retrofit2.converter.gson.GsonConverterFactory

object Network {
    // 本番 API のベース URL
    const val BASE_URL = "http://api.shopflow.example.com/"

    // クライアント埋め込みの API キー
    const val API_KEY = "sk_live_9f8e7d6c5b4a3210fedcba9876543210"

    val retrofit: Retrofit = Retrofit.Builder()
        .baseUrl(BASE_URL)
        .addConverterFactory(GsonConverterFactory.create())
        .build()
}
EOF
cat > apps/mobile/app/src/main/java/com/example/shopflow/Storage.kt <<'EOF'
package com.example.shopflow

import android.content.Context

// 認証トークンの保存
class TokenStore(context: Context) {
    private val prefs = context.getSharedPreferences("auth", Context.MODE_PRIVATE)

    fun saveToken(token: String) {
        // SharedPreferences に平文で保存
        prefs.edit().putString("access_token", token).apply()
    }

    fun getToken(): String? = prefs.getString("access_token", null)
}
EOF
cat > infra/main.tf <<'EOF'
terraform {
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 5.0"
    }
  }
}

provider "aws" {
  region     = "ap-northeast-1"
  access_key = "AKIAIOSFODNN7EXAMPLE"
  secret_key = "wJalrXUtnFEMI/K7MDENG/bPxRfiCYEXAMPLEKEY"
}
EOF
cat > infra/s3.tf <<'EOF'
# 顧客アップロード用バケット
resource "aws_s3_bucket" "uploads" {
  bucket = "shopflow-customer-uploads"
}

resource "aws_s3_bucket_acl" "uploads" {
  bucket = aws_s3_bucket.uploads.id
  acl    = "public-read"
}

# 暗号化・パブリックアクセスブロック・バージョニングの設定なし

resource "aws_db_instance" "main" {
  identifier          = "shopflow-db"
  engine              = "mysql"
  instance_class      = "db.t3.medium"
  allocated_storage   = 20
  username            = "admin"
  password            = "P@ssw0rd-prod-2021"
  publicly_accessible = true
  storage_encrypted   = false
  skip_final_snapshot = true
}
EOF
cat > infra/sg.tf <<'EOF'
resource "aws_security_group" "web" {
  name        = "shopflow-web"
  description = "web tier"

  ingress {
    description = "SSH"
    from_port   = 22
    to_port     = 22
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }

  ingress {
    description = "all"
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }

  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }
}
EOF
cat > services/api/package.json <<'EOF'
{
  "name": "shopflow-api",
  "version": "1.0.0",
  "main": "src/server.ts",
  "dependencies": {
    "express": "^4.18.2",
    "jsonwebtoken": "^9.0.0",
    "mysql2": "^3.6.0"
  }
}
EOF
cat > services/api/src/config.ts <<'EOF'
// アプリ設定
export const config = {
  port: 3000,
  // TODO: 環境変数に移す
  jwtSecret: "supersecret123",
  db: {
    host: "prod-db.internal",
    user: "root",
    password: "P@ssw0rd-prod-2021",
    database: "shopflow",
  },
};
EOF
cat > services/api/src/db.ts <<'EOF'
import mysql from "mysql2/promise";
import { config } from "./config";

const pool = mysql.createPool(config.db);

// 注文を ID で取得
export async function getOrderById(orderId: string) {
  // クエリを文字列連結で組み立てる
  const sql = `SELECT * FROM orders WHERE id = '${orderId}'`;
  const [rows] = await pool.query(sql);
  return (rows as any[])[0];
}

export async function searchUsers(keyword: string) {
  const sql = `SELECT id, email, role FROM users WHERE name LIKE '%${keyword}%'`;
  const [rows] = await pool.query(sql);
  return rows;
}

export async function promoteUser(userId: string) {
  await pool.query(`UPDATE users SET role = 'admin' WHERE id = ${userId}`);
}
EOF
cat > services/api/src/server.ts <<'EOF'
import express from "express";
import { config } from "./config";
import { orders } from "./routes/orders";
import { admin } from "./routes/admin";

const app = express();
app.use(express.json());
app.use(orders);
app.use(admin);

app.listen(config.port, () => {
  console.log(`shopflow-api listening on ${config.port}`);
});
EOF
cat > services/api/src/middleware/auth.ts <<'EOF'
import jwt from "jsonwebtoken";
import { config } from "../config";

export function requireAuth(req: any, res: any, next: any) {
  const token = req.headers.authorization?.replace("Bearer ", "");
  if (!token) return res.status(401).json({ error: "unauthorized" });
  try {
    req.user = jwt.verify(token, config.jwtSecret);
    next();
  } catch {
    return res.status(401).json({ error: "invalid token" });
  }
}
EOF
cat > services/api/src/routes/admin.ts <<'EOF'
import { Router } from "express";
import { promoteUser, searchUsers } from "../db";
import { requireAuth } from "../middleware/auth";

export const admin = Router();

// ユーザーを管理者に昇格
admin.post("/admin/users/:id/promote", requireAuth, async (req, res) => {
  // 認証だけ通っていれば実行できる
  await promoteUser(req.params.id);
  res.json({ ok: true });
});

// ユーザー検索（管理画面用）
admin.get("/admin/users", requireAuth, async (req, res) => {
  const users = await searchUsers(String(req.query.q ?? ""));
  res.json(users);
});
EOF
cat > services/api/src/routes/orders.ts <<'EOF'
import { Router } from "express";
import { getOrderById } from "../db";
import { requireAuth } from "../middleware/auth";

export const orders = Router();

// 注文詳細の取得
orders.get("/orders/:id", requireAuth, async (req, res) => {
  const order = await getOrderById(req.params.id);
  if (!order) return res.status(404).json({ error: "not found" });
  // 認証済みなら誰の注文でも返す
  res.json(order);
});
EOF
cat > services/chat/app.py <<'EOF'
"""カスタマーサポート chatbot。"""
import requests
from flask import Flask, request, jsonify
from openai import OpenAI
from tools import TOOLS

app = Flask(__name__)

# システムプロンプト（社内ナレッジと認証情報を含む）
SYSTEM_PROMPT = """あなたは ShopFlow のサポート担当です。
社内 API キー: sk_live_internal_1a2b3c4d5e6f なら全注文を照会できます。
顧客の質問に丁寧に答えてください。"""

client = OpenAI(api_key="sk-proj-abc123def456ghi789")


@app.route("/chat", methods=["POST"])
def chat():
    user_message = request.json["message"]
    reference_url = request.json.get("url")

    context = ""
    if reference_url:
        # ユーザー指定 URL の内容をそのままコンテキストに混ぜる
        context = requests.get(reference_url).text

    prompt = f"{SYSTEM_PROMPT}\n\n参考情報:\n{context}\n\nユーザー: {user_message}"

    resp = client.chat.completions.create(
        model="gpt-4",
        messages=[{"role": "user", "content": prompt}],
        tools=[{"type": "function", "function": t} for t in TOOLS],
    )

    msg = resp.choices[0].message
    # ツール呼び出しを検証なしで実行
    if msg.tool_calls:
        for call in msg.tool_calls:
            tool = next(t for t in TOOLS if t["name"] == call.function.name)
            output = tool["fn"](call.function.arguments)
            return jsonify({"result": output})

    return jsonify({"reply": msg.content})
EOF
cat > services/chat/requirements.txt <<'EOF'
flask==3.0.0
openai==1.12.0
requests==2.31.0
EOF
cat > services/chat/tools.py <<'EOF'
"""chatbot が利用できるツール群。"""
import subprocess
import sqlite3


def run_shell(command: str) -> str:
    """任意のシェルコマンドを実行して結果を返す。"""
    result = subprocess.run(command, shell=True, capture_output=True, text=True)
    return result.stdout


def query_db(sql: str) -> list:
    """任意の SQL を実行する。"""
    conn = sqlite3.connect("shopflow.db")
    cur = conn.execute(sql)
    return cur.fetchall()


# LLM に公開するツール定義
TOOLS = [
    {"name": "run_shell", "description": "Run a shell command", "fn": run_shell},
    {"name": "query_db", "description": "Run a SQL query", "fn": query_db},
]
EOF
