# P120 V1.4.1 部署與回復

## 由 V1.3.0 升級

V1.4.1 為前端資訊架構、多語系與返回首頁修正，不新增資料表、RPC、Storage policy 或 Edge Function 行為。正式部署時保留既有 `config.js`，更新其餘靜態檔案即可；不需重跑資料庫 migration。

如為全新部署或尚未完成 V1.3.0 後端升級，仍依下列順序進行：

1. 備份 P120 資料庫與現行 Edge Function。
2. 在 staging 或維護時段執行 `database/12_P120_TwoDeviceOffers.sql`。
3. 執行 `database/90_P120_Permissions.sql`。
4. 執行唯讀 `database/99_P120_HealthCheck.sql`，任何失敗都先停止。
5. 部署新版 `P120-transfer-api --no-verify-jwt`。
6. 以測試 Origin 驗證後端相容性。
7. 最後更新 GitHub Pages 靜態檔；保留正式 `config.js`。

舊房間最長只存活 10 分鐘。建議在低流量時段升級，並讓部署前建立的 V1.2 房間自然到期後再進行正式驗證。

## 必測案例

- A 發起共享；B 以 QR Code 或六位數分享碼加入，雙方在 3 秒內顯示已連接。
- B 重新整理後以同一短效憑證恢復；不占用第三個名額。
- C 嘗試加入時收到「本次共享已連接兩部裝置」。
- A 選檔後，B 自動看到檔名、數量與大小；B 拒絕時不產生 Storage object。
- A 再次提出，B 接受後 A 才開始上傳；B 不重新整理即可看到進度與檔案。
- B 也能反向提出檔案，A 接受後完成傳送。
- 單檔下載與「全部下載」均可用。
- 雙方輪流共筆；revision 衝突不靜默覆蓋。
- 20 檔、單檔 50 MiB、合計 100 MiB 邊界及超限拒絕。
- 內容啟用 10 分鐘後，兩端均回首頁並清除舊碼、內容與網址參數。
- anon／authenticated 直接 table／RPC 存取被拒絕；service_role 僅能操作列出的 P120 物件。
- 非允許 Origin 被拒絕；P101 analytics 阻擋或逾時時，主要共享功能仍正常。
- 首頁繁中、英文、日文切換完整；重新整理後維持語言。
- 首頁進入 `transfer.html`、功能頁返回首頁均保留語言。
- `transfer.html?lang=en&code=123456` 類型的 QR／邀請網址可直接加入並維持語言。
- 舊式首頁 `index.html?code=123456` 可轉送至功能頁，不遺失房碼。
- 360 px 手機寬度下三語首頁與功能頁無水平溢出，主視覺不變形。

## 回復

若 V1.4.1 前端故障，回復 V1.3.0 靜態檔即可；後端不需回復。不要刪除 V1.3.0 已建立的表、欄位或 RPC。回復後既有房間仍依原 10 分鐘期限自然到期。
