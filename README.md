# P120 檔案快遞 V1.3.0

免登入、一次兩部裝置的短效共享工具。發起者取得 QR Code 與六位數分享碼；第二部裝置加入後，任一方都可共筆、提出檔案傳送、接受或拒絕，以及下載檔案。對方接受後才上傳，第一筆非空白共筆或第一筆檔案提議會啟動 10 分鐘倒數。

正式網址：<https://bagilu.github.io/P120/>

## V1.3.0 重點

- 首頁用語改為「發起共享／加入共享」。
- 每次共享最多兩部裝置；第三部裝置會得到明確的額滿訊息。
- 同一瀏覽器分頁重新整理會沿用短效裝置憑證，不會被誤認為第三部裝置。
- 裝置只使用粗略類別（電腦／手機／平板），不收集姓名、型號或完整 User-Agent。
- 檔案流程為「選取 → 通知對方 → 接受／拒絕 → 上傳 → 下載」；拒絕前不占用檔案儲存空間。
- 雙方都能提出檔案、接受檔案、下載全部檔案與使用共筆。
- 到期後雙方清除分享碼、QR Code、共筆、檔案清單、短效憑證與網址參數，回到首頁。

## 限制

- 共筆最多 5,000 字；最多 20 個檔案；單檔 50 MiB；合計 100 MiB。
- 同時間只處理一筆尚未完成的檔案提議。
- 內容啟用後保留 10 分鐘；不適合敏感、機密或含個人資料的內容。
- 瀏覽器不能像原生 AirDrop 一樣自動發現附近裝置；P120 以 QR Code／分享碼完成安全配對。

## SBI-P-SDS v3.8 架構

- GitHub Pages 僅包含靜態 HTML／CSS／JavaScript；瀏覽器不直接操作資料表或 View。
- 唯一公開業務入口是 `P120-transfer-api`；資料庫存取僅使用明確命名的 P120 RPC。
- P120 資料表皆啟用並 FORCE RLS；anon／authenticated 無表格權限與業務 RPC 執行權。
- `service_role` 僅存在 Edge Function 的伺服器環境；ZIP 不含 `config.js`、secret 或 service-role key。
- private Storage 只允許上傳至後端預先登記、未過期且不可猜測的路徑；下載使用短效 signed URL。
- P101 分析程式只傳送 P120 專案識別與匿名瀏覽事件，不傳共筆、分享碼、檔名、檔案內容或裝置憑證；分析載入失敗不得影響 P120。

## 從 V1.2.0 升級

1. 備份並在 staging／維護時段執行 `database/12_P120_TwoDeviceOffers.sql`。
2. 執行 `database/90_P120_Permissions.sql`。
3. 執行 `database/99_P120_HealthCheck.sql`；所有 `Passed` 必須為 `true`。
4. 重新部署 `P120-transfer-api`：

```bash
supabase functions deploy P120-transfer-api --no-verify-jwt
```

5. 更新 GitHub Pages 靜態檔；保留正式環境既有 `config.js`。
6. 按 `docs/DEPLOYMENT.md` 進行兩部裝置端對端驗證後，再切換正式流量。

全新部署依 `database/README.md` 執行 `01` 至 `12`、`90`，最後執行 `99`。

## P101 註冊（獨立管理範圍）

公開頁已載入 P101 analytics。`database/P101_analytics_registration.sql` 與 `database/P101_analytics_verification.sql` **只能由 P101 中央 Supabase 的授權管理者執行**，不得放進 P120 migration，也不得在 P120 Supabase 執行。未取得中央資料庫查詢結果前，只能標示「待註冊／待驗證」，不可宣稱已完成。

## 前端設定

ZIP 只提供 `config-sample.js`。部署時另建 `config.js`，只填公開 Supabase URL 與 anon／publishable key。禁止放入 `service_role`、secret key 或其他機密。

## 交付前檢查

```bash
bash scripts/check-p120-scope.sh
```

另須以 anon、authenticated、service_role 驗證 allow／deny、兩裝置上限、重新整理恢復、接受／拒絕、到期與清理。詳見 `docs/SDS_v3.8_COMPLIANCE.md`。
