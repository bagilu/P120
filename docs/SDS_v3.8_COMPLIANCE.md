# SBI-P-SDS v3.8 檢核表（P120 V1.3.0）

`PASS` 可由原始碼／ZIP 靜態驗證；`REVIEW` 需 staging、正式環境或授權管理者驗證；`N/A` 為有理由不適用。

| QA | 狀態 | 證據／待辦 |
|---|---|---|
| QA-01 | PASS | 同名外層資料夾、README、版本、前端、資料庫與部署文件齊全。 |
| QA-02 | PASS | 不含 `config.js`、service-role key 或 secrets。 |
| QA-03 | PASS | 靜態 HTML／CSS／JS。 |
| QA-04 | PASS | 前端無 `.from()`／table CRUD。 |
| QA-05 | PASS | Edge 只呼叫 P120 RPC；Storage 限 P120 bucket。 |
| QA-06 | PASS | P120 表格 ENABLE／FORCE RLS。 |
| QA-07 | PASS | anon／authenticated 表格與業務 RPC 權限撤銷。 |
| QA-08 | PASS | service_role 僅取得列出的 P120 權限。 |
| QA-09 | PASS | 新 RPC 為 SECURITY INVOKER 與固定 `search_path`。 |
| QA-10 | PASS | 無全 schema grant、default privilege 或 drop schema。 |
| QA-11 | PASS | private bucket 與後端預登記路徑。 |
| QA-12 | PASS | signed URL 不超過共享剩餘時間。 |
| QA-13 | PASS | Origin allowlist、輸入驗證、檔名清理、rate limit。 |
| QA-14 | PASS | token 僅存 SHA-256；交易鎖與唯一角色限制兩裝置。 |
| QA-15 | PASS | 接受前只存 metadata，不建立 Storage object。 |
| QA-16 | PASS | 共筆 revision 衝突保護。 |
| QA-17 | PASS | 到期前後端拒絕、清狀態並進入清理。 |
| QA-18 | REVIEW | staging 驗證同步、重新整理恢復、第三端拒絕。 |
| QA-19 | REVIEW | staging 驗證接受／拒絕、反向傳送、全部下載。 |
| QA-20 | REVIEW | 三種角色執行 HealthCheck 與負向測試。 |
| QA-21 | PASS | 部署順序與回復方案已記載。 |
| QA-22 | PASS | Version／cache busting 一致為 V1.3.0。 |
| QA-23 | PASS | 響應式、鍵盤按鈕、live region、reduced motion。 |
| QA-24 | PASS | 頁首／頁尾「好玩實驗室」皆連至 P101。 |
| QA-25 | PASS | analytics script 在 body 尾端且一次。 |
| QA-26 | PASS | project 與 endpoint 正確。 |
| QA-27 | PASS | CSP 允許且 defer；失敗不阻斷主功能。 |
| QA-28 | REVIEW | P101 中央註冊待授權管理者驗證。 |
| QA-29 | PASS | 已完成 identification review。 |
| QA-30 | N/A | 不主張 SDG。 |
| QA-31 | REVIEW | WCAG 2.2 AA 尚待完整稽核。 |
| QA-32 | N/A | 非 OER。 |
| QA-33 | REVIEW | 未取得核准，不放 SBI-SC／合規徽章。 |
| QA-34 | PASS | README 說明分析隱私與失敗隔離。 |
| QA-35 | REVIEW | 部署後兩台真實裝置最終驗收。 |

結論：原始碼層級可交付測試；中央註冊、身分測試、端對端與 WCAG 稽核仍為 `REVIEW`，不宣稱正式合規認證。
