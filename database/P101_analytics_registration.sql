-- 僅供 P101 中央 Supabase 授權管理者執行；不可在 P120 Supabase 執行。
INSERT INTO p101_analytics."TblP101AnalyticsProjects" ("ProjectCode","AllowedOrigin","IsActive")
VALUES ('P120','https://bagilu.github.io',true)
ON CONFLICT ("ProjectCode") DO UPDATE SET "AllowedOrigin"=EXCLUDED."AllowedOrigin","IsActive"=EXCLUDED."IsActive";
