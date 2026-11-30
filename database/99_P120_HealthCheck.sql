-- P120 唯讀健康檢查。所有檢查均限定 P120 物件。

SELECT 'TblP120Transfer exists' AS "CheckItem",
       (to_regclass('public."TblP120Transfer"') IS NOT NULL) AS "Passed";

SELECT 'TblP120File exists' AS "CheckItem",
       (to_regclass('public."TblP120File"') IS NOT NULL) AS "Passed";

SELECT 'TblP120RateLimit exists' AS "CheckItem",
       (to_regclass('public."TblP120RateLimit"') IS NOT NULL) AS "Passed";

SELECT c.relname AS "TableName", c.relrowsecurity AS "RlsEnabled", c.relforcerowsecurity AS "RlsForced"
FROM pg_class c
JOIN pg_namespace n ON n.oid = c.relnamespace
WHERE n.nspname = 'public'
  AND c.relname IN ('TblP120Transfer', 'TblP120File', 'TblP120RateLimit')
ORDER BY c.relname;

SELECT 'anon cannot read TblP120Transfer' AS "CheckItem",
       NOT has_table_privilege('anon', 'public."TblP120Transfer"', 'SELECT') AS "Passed";

SELECT 'authenticated cannot read TblP120Transfer' AS "CheckItem",
       NOT has_table_privilege('authenticated', 'public."TblP120Transfer"', 'SELECT') AS "Passed";

SELECT 'service_role can operate P120 transfer table' AS "CheckItem",
       has_table_privilege('service_role', 'public."TblP120Transfer"', 'SELECT, INSERT, UPDATE, DELETE') AS "Passed";

SELECT 'P120 bucket is private and 50 MiB' AS "CheckItem",
       EXISTS (
         SELECT 1 FROM storage.buckets
         WHERE id = 'p120-temp-files'
           AND public = false
           AND file_size_limit = 52428800
       ) AS "Passed";

SELECT 'No P120 anon/authenticated policies' AS "CheckItem",
       NOT EXISTS (
         SELECT 1 FROM pg_policies
         WHERE schemaname = 'public'
           AND tablename IN ('TblP120Transfer', 'TblP120File', 'TblP120RateLimit')
           AND (roles @> ARRAY['anon']::name[] OR roles @> ARRAY['authenticated']::name[] OR roles @> ARRAY['public']::name[])
       ) AS "Passed";

SELECT 'P120CheckRateLimit exists' AS "CheckItem",
       (to_regprocedure('public."P120CheckRateLimit"(text,text,integer,integer)') IS NOT NULL) AS "Passed";

SELECT 'P120CanUploadStorageObject exists' AS "CheckItem",
       (to_regprocedure('public."P120CanUploadStorageObject"(text)') IS NOT NULL) AS "Passed";

SELECT 'P120 Storage INSERT policy is narrowly scoped' AS "CheckItem",
       EXISTS (
         SELECT 1 FROM pg_policies
         WHERE schemaname = 'storage'
           AND tablename = 'objects'
           AND policyname = 'PolP120SignedUploadInsert'
           AND cmd = 'INSERT'
           AND roles = ARRAY['anon']::name[]
           AND with_check LIKE '%p120-temp-files%'
           AND with_check LIKE '%P120CanUploadStorageObject%'
       ) AS "Passed";

SELECT 'V1.1 shared note columns exist' AS "CheckItem",
       EXISTS (SELECT 1 FROM information_schema.columns WHERE table_schema='public' AND table_name='TblP120Transfer' AND column_name='NoteRevision') AS "Passed";

SELECT 'V1.1 RPC functions exist' AS "CheckItem",
       to_regprocedure('public."P120CreateRoom"(uuid,text,text)') IS NOT NULL
       AND to_regprocedure('public."P120GetRoom"(text)') IS NOT NULL
       AND to_regprocedure('public."P120UpdateNote"(text,text,bigint)') IS NOT NULL
       AND to_regprocedure('public."P120PrepareUpload"(text,uuid,jsonb)') IS NOT NULL AS "Passed";

SELECT 'anon cannot execute V1.1 room RPC' AS "CheckItem",
       NOT has_function_privilege('anon','public."P120GetRoom"(text)','EXECUTE') AS "Passed";

SELECT 'authenticated cannot execute V1.1 room RPC' AS "CheckItem",
       NOT has_function_privilege('authenticated','public."P120GetRoom"(text)','EXECUTE') AS "Passed";

SELECT 'service_role can execute V1.1 room RPC' AS "CheckItem",
       has_function_privilege('service_role','public."P120GetRoom"(text)','EXECUTE') AS "Passed";

SELECT 'V1.3 participant and offer tables exist' AS "CheckItem",
       to_regclass('public."TblP120Participant"') IS NOT NULL
       AND to_regclass('public."TblP120Offer"') IS NOT NULL AS "Passed";

SELECT c.relname AS "TableName", c.relrowsecurity AS "RlsEnabled", c.relforcerowsecurity AS "RlsForced"
FROM pg_class c JOIN pg_namespace n ON n.oid=c.relnamespace
WHERE n.nspname='public' AND c.relname IN ('TblP120Participant','TblP120Offer') ORDER BY c.relname;

SELECT 'anon/authenticated cannot read V1.3 tables' AS "CheckItem",
       NOT has_table_privilege('anon','public."TblP120Participant"','SELECT')
       AND NOT has_table_privilege('authenticated','public."TblP120Participant"','SELECT')
       AND NOT has_table_privilege('anon','public."TblP120Offer"','SELECT')
       AND NOT has_table_privilege('authenticated','public."TblP120Offer"','SELECT') AS "Passed";

SELECT 'V1.3 RPC set exists' AS "CheckItem",
       to_regprocedure('public."P120CreateTwoDeviceRoom"(uuid,text,text,text)') IS NOT NULL
       AND to_regprocedure('public."P120JoinTwoDeviceRoom"(text,text,text)') IS NOT NULL
       AND to_regprocedure('public."P120SyncTwoDeviceRoom"(text,text)') IS NOT NULL
       AND to_regprocedure('public."P120CreateOffer"(text,text,uuid,jsonb,bigint)') IS NOT NULL
       AND to_regprocedure('public."P120RespondOffer"(text,text,uuid,boolean)') IS NOT NULL AS "Passed";

SELECT 'anon denied V1.3 RPC; service_role allowed' AS "CheckItem",
       NOT has_function_privilege('anon','public."P120SyncTwoDeviceRoom"(text,text)','EXECUTE')
       AND NOT has_function_privilege('authenticated','public."P120SyncTwoDeviceRoom"(text,text)','EXECUTE')
       AND has_function_privilege('service_role','public."P120SyncTwoDeviceRoom"(text,text)','EXECUTE') AS "Passed";
