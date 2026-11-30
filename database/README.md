# P120 Database 部署說明（V1.3.0）

## 執行順序

全新部署依檔名前綴由小到大執行 `01` 至 `12`，再執行 `90_P120_Permissions.sql`；最後單獨執行 `99_P120_HealthCheck.sql` 驗證。

既有 V1.2.0 正式環境升級時，只執行：

1. `12_P120_TwoDeviceOffers.sql`
2. `90_P120_Permissions.sql`
3. `99_P120_HealthCheck.sql`（唯讀檢查）

不要重跑 `01` 至 `10`，也不要重建既有資料表。

## P-SDS 範圍聲明

本目錄只允許操作：

- `public."TblP120Transfer"`
- `public."TblP120File"`
- `public."TblP120RateLimit"`
- `public."TblP120Participant"`
- `public."TblP120Offer"`
- `public."P120CheckRateLimit"(...)`
- 所有名稱以 `P120` 開頭、且由本目錄明確列出的 RPC
- Storage bucket `p120-temp-files`
- Storage policy `PolP120SignedUploadInsert`

不允許：

- `GRANT`／`REVOKE ... ALL TABLES IN SCHEMA public`
- `ALTER DEFAULT PRIVILEGES`
- `DROP SCHEMA public`
- 修改其他 `TblPxx...`、RPC、policy、trigger或 bucket
- 以 SQL 直接刪除 `storage.objects` metadata

P120 五張 public 資料表均不建立 anon／authenticated policy。瀏覽器只呼叫 Edge Function；Edge Function 對資料庫只呼叫 P120 RPC。Storage 只有一條 P120 專屬 anon INSERT policy，且必須同時符合 bucket、不可猜測的完整物件路徑、pending 狀態、有效分享空間及期限；沒有 SELECT、UPDATE 或 DELETE policy。

## 重複部署

建表與索引採 `IF NOT EXISTS`。`09_CreateStorage.sql` 只會建立或校正 ID 完全等於 `p120-temp-files` 的 bucket。權限修復檔只調整明確列出的 P120 表與函式權限。

若未來欄位或函式回傳型別需要變更，應新增版本化 migration；不要以會影響其他專案的全域 SQL處理。
