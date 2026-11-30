# P120-transfer-api V1.3.0

公開 JSON actions：`create-room`、`join-room`、`sync-room`、`update-note`、`create-offer`、`respond-offer`、`prepare-upload`、`complete-upload`、`cancel-upload`、`create-download-url`。

所有房內 action 都使用該裝置的短效 token；資料庫只儲存 SHA-256。Edge 使用伺服器端 `service_role` 呼叫 P120 專屬 RPC，不直接操作 public table。Private Storage 的列出、簽署下載與清理由 Edge 執行。

```bash
supabase functions deploy P120-transfer-api --no-verify-jwt
```

Supabase 提供 `SUPABASE_URL`、`SUPABASE_SERVICE_ROLE_KEY`。另設定 `P120_ALLOWED_ORIGINS`、`P120_RATE_LIMIT_SALT`。不得把 service role key 放入前端或 ZIP。
