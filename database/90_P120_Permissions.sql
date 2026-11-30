-- P120 權限修復檔。可重複執行，且只觸及 P120 明確列出的物件。

REVOKE ALL PRIVILEGES ON TABLE public."TblP120Transfer" FROM anon, authenticated;
REVOKE ALL PRIVILEGES ON TABLE public."TblP120File" FROM anon, authenticated;
REVOKE ALL PRIVILEGES ON TABLE public."TblP120RateLimit" FROM anon, authenticated;

GRANT SELECT, INSERT, UPDATE, DELETE ON TABLE public."TblP120Transfer" TO service_role;
GRANT SELECT, INSERT, UPDATE, DELETE ON TABLE public."TblP120File" TO service_role;
GRANT SELECT, INSERT, UPDATE, DELETE ON TABLE public."TblP120RateLimit" TO service_role;

REVOKE ALL PRIVILEGES ON FUNCTION public."P120CheckRateLimit"(text, text, integer, integer) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public."P120CheckRateLimit"(text, text, integer, integer) TO service_role;

REVOKE ALL PRIVILEGES ON FUNCTION public."P120CanUploadStorageObject"(text) FROM PUBLIC, authenticated;
GRANT EXECUTE ON FUNCTION public."P120CanUploadStorageObject"(text) TO anon, service_role;

REVOKE ALL PRIVILEGES ON FUNCTION public."P120CreateRoom"(uuid,text,text),public."P120GetRoom"(text),public."P120UpdateNote"(text,text,bigint),public."P120PrepareUpload"(text,uuid,jsonb),public."P120CompleteUpload"(text,uuid,jsonb),public."P120CancelUpload"(text,uuid),public."P120GetDownloadFile"(text,uuid),public."P120ListCleanupRooms"(integer),public."P120ListRoomObjects"(uuid),public."P120FinalizeRoomDelete"(uuid),public."P120PurgeDeletedRooms"() FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public."P120CreateRoom"(uuid,text,text),public."P120GetRoom"(text),public."P120UpdateNote"(text,text,bigint),public."P120PrepareUpload"(text,uuid,jsonb),public."P120CompleteUpload"(text,uuid,jsonb),public."P120CancelUpload"(text,uuid),public."P120GetDownloadFile"(text,uuid),public."P120ListCleanupRooms"(integer),public."P120ListRoomObjects"(uuid),public."P120FinalizeRoomDelete"(uuid),public."P120PurgeDeletedRooms"() TO service_role;

UPDATE storage.buckets
SET public = false,
    file_size_limit = 52428800,
    allowed_mime_types = NULL
WHERE id = 'p120-temp-files';

-- V1.3.0：雙裝置與檔案接受流程。
REVOKE ALL PRIVILEGES ON TABLE public."TblP120Participant", public."TblP120Offer" FROM PUBLIC, anon, authenticated;
GRANT SELECT, INSERT, UPDATE, DELETE ON TABLE public."TblP120Participant", public."TblP120Offer" TO service_role;

REVOKE ALL PRIVILEGES ON FUNCTION public."P120CreateTwoDeviceRoom"(uuid,text,text,text),public."P120JoinTwoDeviceRoom"(text,text,text),public."P120SyncTwoDeviceRoom"(text,text),public."P120UpdateNoteV13"(text,text,text,bigint),public."P120CreateOffer"(text,text,uuid,jsonb,bigint),public."P120RespondOffer"(text,text,uuid,boolean),public."P120PrepareOfferUpload"(text,text,uuid,uuid,jsonb),public."P120CompleteOfferUpload"(text,text,uuid,uuid,jsonb),public."P120CancelOfferUpload"(text,text,uuid,uuid),public."P120GetDownloadFileV13"(text,text,uuid) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public."P120CreateTwoDeviceRoom"(uuid,text,text,text),public."P120JoinTwoDeviceRoom"(text,text,text),public."P120SyncTwoDeviceRoom"(text,text),public."P120UpdateNoteV13"(text,text,text,bigint),public."P120CreateOffer"(text,text,uuid,jsonb,bigint),public."P120RespondOffer"(text,text,uuid,boolean),public."P120PrepareOfferUpload"(text,text,uuid,uuid,jsonb),public."P120CompleteOfferUpload"(text,text,uuid,uuid,jsonb),public."P120CancelOfferUpload"(text,text,uuid,uuid),public."P120GetDownloadFileV13"(text,text,uuid) TO service_role;
