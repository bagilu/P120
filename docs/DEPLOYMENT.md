# P120 V1.3.0 部署與回復

## 升級順序（不得顛倒）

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

## 回復

若前端故障，先回復 V1.2.0 靜態檔與 Edge Function。`12` 新增的表、欄位與 RPC 可暫時保留；不要在正式資料庫直接 DROP。回復後新式兩裝置房間不保證可被 V1.2.0 使用，應等待最長 10 分鐘讓它們到期並由清理程序移除。
