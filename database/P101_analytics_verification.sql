-- 僅供 P101 中央 Supabase 授權管理者唯讀驗證；不可在 P120 Supabase 執行。
SELECT "ProjectCode","AllowedOrigin","IsActive" FROM p101_analytics."TblP101AnalyticsProjects" WHERE "ProjectCode"='P120';
