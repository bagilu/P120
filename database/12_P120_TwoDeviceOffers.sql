-- P120 V1.3.0：一次兩部裝置、先接受再上傳。
-- 僅建立或修改 P120 明確命名的物件；可在 V1.2.0 後重複執行。

CREATE TABLE IF NOT EXISTS public."TblP120Participant" (
  "ParticipantID" uuid PRIMARY KEY,
  "TransferID" uuid NOT NULL REFERENCES public."TblP120Transfer"("TransferID") ON DELETE CASCADE,
  "DeviceTokenHash" text NOT NULL,
  "DeviceKind" text NOT NULL DEFAULT 'device',
  "ParticipantRole" text NOT NULL,
  "JoinedAt" timestamptz NOT NULL DEFAULT now(),
  "LastSeenAt" timestamptz NOT NULL DEFAULT now(),
  CONSTRAINT "UqP120ParticipantToken" UNIQUE ("TransferID", "DeviceTokenHash"),
  CONSTRAINT "UqP120ParticipantRole" UNIQUE ("TransferID", "ParticipantRole"),
  CONSTRAINT "CkP120ParticipantHash" CHECK (char_length("DeviceTokenHash") = 64),
  CONSTRAINT "CkP120ParticipantKind" CHECK ("DeviceKind" IN ('computer','mobile','tablet','device')),
  CONSTRAINT "CkP120ParticipantRole" CHECK ("ParticipantRole" IN ('initiator','joiner'))
);

CREATE TABLE IF NOT EXISTS public."TblP120Offer" (
  "OfferID" uuid PRIMARY KEY,
  "TransferID" uuid NOT NULL REFERENCES public."TblP120Transfer"("TransferID") ON DELETE CASCADE,
  "SenderParticipantID" uuid NOT NULL REFERENCES public."TblP120Participant"("ParticipantID") ON DELETE CASCADE,
  "RecipientParticipantID" uuid NOT NULL REFERENCES public."TblP120Participant"("ParticipantID") ON DELETE CASCADE,
  "Status" text NOT NULL DEFAULT 'pending',
  "Manifest" jsonb NOT NULL,
  "DeclaredTotalBytes" bigint NOT NULL,
  "UploadBatchID" uuid,
  "CreatedAt" timestamptz NOT NULL DEFAULT now(),
  "RespondedAt" timestamptz,
  "CompletedAt" timestamptz,
  CONSTRAINT "CkP120OfferStatus" CHECK ("Status" IN ('pending','accepted','uploading','ready','rejected','cancelled','failed')),
  CONSTRAINT "CkP120OfferManifest" CHECK (jsonb_typeof("Manifest") = 'array' AND jsonb_array_length("Manifest") BETWEEN 1 AND 20),
  CONSTRAINT "CkP120OfferBytes" CHECK ("DeclaredTotalBytes" BETWEEN 0 AND 104857600),
  CONSTRAINT "CkP120OfferParties" CHECK ("SenderParticipantID" <> "RecipientParticipantID")
);

ALTER TABLE public."TblP120File" ADD COLUMN IF NOT EXISTS "OfferID" uuid REFERENCES public."TblP120Offer"("OfferID") ON DELETE CASCADE;
CREATE INDEX IF NOT EXISTS "IxP120ParticipantTransfer" ON public."TblP120Participant" ("TransferID", "LastSeenAt");
CREATE INDEX IF NOT EXISTS "IxP120OfferTransfer" ON public."TblP120Offer" ("TransferID", "CreatedAt");
CREATE INDEX IF NOT EXISTS "IxP120FileOffer" ON public."TblP120File" ("OfferID") WHERE "OfferID" IS NOT NULL;

ALTER TABLE public."TblP120Participant" ENABLE ROW LEVEL SECURITY;
ALTER TABLE public."TblP120Participant" FORCE ROW LEVEL SECURITY;
ALTER TABLE public."TblP120Offer" ENABLE ROW LEVEL SECURITY;
ALTER TABLE public."TblP120Offer" FORCE ROW LEVEL SECURITY;

CREATE OR REPLACE FUNCTION public."P120CreateTwoDeviceRoom"(p_request_id uuid,p_token_hash text,p_device_kind text,p_room_code text)
RETURNS jsonb LANGUAGE plpgsql SECURITY INVOKER SET search_path=public,pg_temp AS $$
DECLARE v public."TblP120Transfer"%ROWTYPE; v_participant uuid; v_now timestamptz:=clock_timestamp();
BEGIN
  IF p_request_id IS NULL OR char_length(COALESCE(p_token_hash,''))<>64 OR p_device_kind NOT IN ('computer','mobile','tablet','device') OR p_room_code!~'^[0-9]{6}$' THEN RAISE EXCEPTION 'P120_BAD_REQUEST'; END IF;
  SELECT * INTO v FROM public."TblP120Transfer" WHERE "RequestID"=p_request_id FOR UPDATE;
  IF FOUND THEN
    SELECT "ParticipantID" INTO v_participant FROM public."TblP120Participant" WHERE "TransferID"=v."TransferID" AND "DeviceTokenHash"=p_token_hash;
    IF NOT FOUND THEN RAISE EXCEPTION 'P120_INVALID_TOKEN'; END IF;
  ELSE
    INSERT INTO public."TblP120Transfer"("TransferID","RequestID","RoomCode","UploadTokenHash","Status","ExpectedFileCount","DeclaredTotalBytes","ActualTotalBytes","CreatedAt","UploadDeadlineAt","LastActivityAt")
    VALUES(gen_random_uuid(),p_request_id,p_room_code,p_token_hash,'waiting',0,0,0,v_now,v_now+interval '10 minutes',v_now) RETURNING * INTO v;
    v_participant:=gen_random_uuid();
    INSERT INTO public."TblP120Participant"("ParticipantID","TransferID","DeviceTokenHash","DeviceKind","ParticipantRole") VALUES(v_participant,v."TransferID",p_token_hash,p_device_kind,'initiator');
  END IF;
  RETURN jsonb_build_object('roomCode',v."RoomCode",'participantId',v_participant,'deviceKind',p_device_kind,'peerJoined',false,'noteText',v."NoteText",'noteRevision',v."NoteRevision",'expiresAt',v."ExpiresAt",'files','[]'::jsonb,'offers','[]'::jsonb);
END;$$;

CREATE OR REPLACE FUNCTION public."P120JoinTwoDeviceRoom"(p_room_code text,p_token_hash text,p_device_kind text)
RETURNS jsonb LANGUAGE plpgsql SECURITY INVOKER SET search_path=public,pg_temp AS $$
DECLARE v public."TblP120Transfer"%ROWTYPE; v_participant uuid; v_count integer; v_now timestamptz:=clock_timestamp();
BEGIN
  IF p_room_code!~'^[0-9]{6}$' OR char_length(COALESCE(p_token_hash,''))<>64 OR p_device_kind NOT IN ('computer','mobile','tablet','device') THEN RAISE EXCEPTION 'P120_BAD_REQUEST'; END IF;
  SELECT * INTO v FROM public."TblP120Transfer" WHERE "RoomCode"=p_room_code FOR UPDATE;
  IF NOT FOUND THEN RAISE EXCEPTION 'P120_ROOM_NOT_FOUND'; END IF;
  IF (v."Status"='waiting' AND v."UploadDeadlineAt"<=v_now) OR (v."Status"='ready' AND v."ExpiresAt"<=v_now) OR v."Status" NOT IN ('waiting','ready') THEN RAISE EXCEPTION 'P120_ROOM_EXPIRED'; END IF;
  SELECT "ParticipantID" INTO v_participant FROM public."TblP120Participant" WHERE "TransferID"=v."TransferID" AND "DeviceTokenHash"=p_token_hash;
  IF NOT FOUND THEN
    SELECT count(*) INTO v_count FROM public."TblP120Participant" WHERE "TransferID"=v."TransferID";
    IF v_count>=2 THEN RAISE EXCEPTION 'P120_ROOM_FULL'; END IF;
    v_participant:=gen_random_uuid();
    INSERT INTO public."TblP120Participant"("ParticipantID","TransferID","DeviceTokenHash","DeviceKind","ParticipantRole") VALUES(v_participant,v."TransferID",p_token_hash,p_device_kind,'joiner');
  ELSE
    UPDATE public."TblP120Participant" SET "LastSeenAt"=v_now WHERE "ParticipantID"=v_participant;
  END IF;
  RETURN jsonb_build_object('roomCode',v."RoomCode",'participantId',v_participant,'deviceKind',p_device_kind,'peerJoined',true,'noteText',v."NoteText",'noteRevision',v."NoteRevision",'expiresAt',v."ExpiresAt");
END;$$;

CREATE OR REPLACE FUNCTION public."P120SyncTwoDeviceRoom"(p_room_code text,p_token_hash text)
RETURNS jsonb LANGUAGE plpgsql SECURITY INVOKER SET search_path=public,pg_temp AS $$
DECLARE v public."TblP120Transfer"%ROWTYPE; p public."TblP120Participant"%ROWTYPE; peer public."TblP120Participant"%ROWTYPE; v_files jsonb; v_offers jsonb; v_now timestamptz:=clock_timestamp();
BEGIN
  SELECT * INTO v FROM public."TblP120Transfer" WHERE "RoomCode"=p_room_code;
  IF NOT FOUND THEN RAISE EXCEPTION 'P120_ROOM_NOT_FOUND'; END IF;
  IF (v."Status"='waiting' AND v."UploadDeadlineAt"<=v_now) OR (v."Status"='ready' AND v."ExpiresAt"<=v_now) OR v."Status" NOT IN ('waiting','ready') THEN RAISE EXCEPTION 'P120_ROOM_EXPIRED'; END IF;
  SELECT * INTO p FROM public."TblP120Participant" WHERE "TransferID"=v."TransferID" AND "DeviceTokenHash"=p_token_hash;
  IF NOT FOUND THEN RAISE EXCEPTION 'P120_INVALID_TOKEN'; END IF;
  UPDATE public."TblP120Participant" SET "LastSeenAt"=v_now WHERE "ParticipantID"=p."ParticipantID";
  SELECT * INTO peer FROM public."TblP120Participant" WHERE "TransferID"=v."TransferID" AND "ParticipantID"<>p."ParticipantID";
  SELECT COALESCE(jsonb_agg(jsonb_build_object('fileId',f."FileID",'offerId',f."OfferID",'name',f."OriginalFileName",'size',f."ActualBytes") ORDER BY f."CreatedAt",f."SortOrder"),'[]'::jsonb) INTO v_files FROM public."TblP120File" f WHERE f."TransferID"=v."TransferID" AND f."UploadStatus"='verified';
  SELECT COALESCE(jsonb_agg(jsonb_build_object('offerId',o."OfferID",'direction',CASE WHEN o."SenderParticipantID"=p."ParticipantID" THEN 'outgoing' ELSE 'incoming' END,'status',o."Status",'manifest',o."Manifest",'totalBytes',o."DeclaredTotalBytes",'createdAt',o."CreatedAt") ORDER BY o."CreatedAt" DESC),'[]'::jsonb) INTO v_offers FROM public."TblP120Offer" o WHERE o."TransferID"=v."TransferID";
  RETURN jsonb_build_object('roomCode',v."RoomCode",'participantId',p."ParticipantID",'peerJoined',peer."ParticipantID" IS NOT NULL,'peerConnected',peer."LastSeenAt">v_now-interval '12 seconds','peerDeviceKind',peer."DeviceKind",'noteText',v."NoteText",'noteRevision',v."NoteRevision",'expiresAt',v."ExpiresAt",'totalBytes',v."ActualTotalBytes",'files',v_files,'offers',v_offers);
END;$$;

CREATE OR REPLACE FUNCTION public."P120UpdateNoteV13"(p_room_code text,p_token_hash text,p_note_text text,p_expected_revision bigint)
RETURNS jsonb LANGUAGE plpgsql SECURITY INVOKER SET search_path=public,pg_temp AS $$
DECLARE v public."TblP120Transfer"%ROWTYPE; v_now timestamptz:=clock_timestamp();
BEGIN
  IF char_length(COALESCE(p_note_text,''))>5000 OR p_expected_revision<0 THEN RAISE EXCEPTION 'P120_BAD_REQUEST'; END IF;
  SELECT t.* INTO v FROM public."TblP120Transfer" t JOIN public."TblP120Participant" p ON p."TransferID"=t."TransferID" AND p."DeviceTokenHash"=p_token_hash WHERE t."RoomCode"=p_room_code FOR UPDATE OF t;
  IF NOT FOUND THEN RAISE EXCEPTION 'P120_INVALID_TOKEN'; END IF;
  IF (v."Status"='waiting' AND v."UploadDeadlineAt"<=v_now) OR (v."Status"='ready' AND v."ExpiresAt"<=v_now) THEN RAISE EXCEPTION 'P120_ROOM_EXPIRED'; END IF;
  IF v."NoteRevision"<>p_expected_revision THEN RETURN jsonb_build_object('conflict',true,'noteText',v."NoteText",'noteRevision',v."NoteRevision",'expiresAt',v."ExpiresAt"); END IF;
  IF v."Status"='waiting' AND p_note_text<>'' THEN v."Status":='ready'; v."ExpiresAt":=v_now+interval '10 minutes'; END IF;
  UPDATE public."TblP120Transfer" SET "NoteText"=p_note_text,"NoteRevision"="NoteRevision"+1,"NoteUpdatedAt"=v_now,"LastActivityAt"=v_now,"Status"=v."Status","CompletedAt"=CASE WHEN v."Status"='ready' THEN COALESCE("CompletedAt",v_now) ELSE "CompletedAt" END,"ExpiresAt"=v."ExpiresAt","UploadDeadlineAt"=CASE WHEN v."Status"='ready' THEN v."ExpiresAt" ELSE "UploadDeadlineAt" END WHERE "TransferID"=v."TransferID" RETURNING "NoteRevision","ExpiresAt" INTO v."NoteRevision",v."ExpiresAt";
  RETURN jsonb_build_object('conflict',false,'noteText',p_note_text,'noteRevision',v."NoteRevision",'expiresAt',v."ExpiresAt");
END;$$;

CREATE OR REPLACE FUNCTION public."P120CreateOffer"(p_room_code text,p_token_hash text,p_offer_id uuid,p_manifest jsonb,p_total_bytes bigint)
RETURNS jsonb LANGUAGE plpgsql SECURITY INVOKER SET search_path=public,pg_temp AS $$
DECLARE v public."TblP120Transfer"%ROWTYPE; sender uuid; recipient uuid; v_now timestamptz:=clock_timestamp();
BEGIN
  IF p_offer_id IS NULL OR jsonb_typeof(p_manifest)<>'array' OR jsonb_array_length(p_manifest) NOT BETWEEN 1 AND 20 OR p_total_bytes NOT BETWEEN 0 AND 104857600 THEN RAISE EXCEPTION 'P120_BAD_REQUEST'; END IF;
  SELECT t.* INTO v FROM public."TblP120Transfer" t JOIN public."TblP120Participant" p ON p."TransferID"=t."TransferID" AND p."DeviceTokenHash"=p_token_hash WHERE t."RoomCode"=p_room_code FOR UPDATE OF t;
  IF NOT FOUND THEN RAISE EXCEPTION 'P120_INVALID_TOKEN'; END IF;
  SELECT "ParticipantID" INTO sender FROM public."TblP120Participant" WHERE "TransferID"=v."TransferID" AND "DeviceTokenHash"=p_token_hash;
  IF (v."Status"='waiting' AND v."UploadDeadlineAt"<=v_now) OR (v."Status"='ready' AND v."ExpiresAt"<=v_now) THEN RAISE EXCEPTION 'P120_ROOM_EXPIRED'; END IF;
  SELECT "ParticipantID" INTO recipient FROM public."TblP120Participant" WHERE "TransferID"=v."TransferID" AND "ParticipantID"<>sender;
  IF NOT FOUND THEN RAISE EXCEPTION 'P120_PEER_REQUIRED'; END IF;
  IF EXISTS(SELECT 1 FROM public."TblP120Offer" WHERE "TransferID"=v."TransferID" AND "Status" IN ('pending','accepted','uploading')) THEN RAISE EXCEPTION 'P120_OFFER_BUSY'; END IF;
  INSERT INTO public."TblP120Offer"("OfferID","TransferID","SenderParticipantID","RecipientParticipantID","Manifest","DeclaredTotalBytes") VALUES(p_offer_id,v."TransferID",sender,recipient,p_manifest,p_total_bytes);
  IF v."Status"='waiting' THEN UPDATE public."TblP120Transfer" SET "Status"='ready',"CompletedAt"=v_now,"ExpiresAt"=v_now+interval '10 minutes',"UploadDeadlineAt"=v_now+interval '10 minutes',"LastActivityAt"=v_now WHERE "TransferID"=v."TransferID" RETURNING "ExpiresAt" INTO v."ExpiresAt"; END IF;
  RETURN jsonb_build_object('offerId',p_offer_id,'status','pending','expiresAt',v."ExpiresAt");
END;$$;

CREATE OR REPLACE FUNCTION public."P120RespondOffer"(p_room_code text,p_token_hash text,p_offer_id uuid,p_accept boolean)
RETURNS jsonb LANGUAGE plpgsql SECURITY INVOKER SET search_path=public,pg_temp AS $$
DECLARE v_offer public."TblP120Offer"%ROWTYPE; participant uuid;
BEGIN
  SELECT p."ParticipantID" INTO participant FROM public."TblP120Transfer" t JOIN public."TblP120Participant" p ON p."TransferID"=t."TransferID" AND p."DeviceTokenHash"=p_token_hash WHERE t."RoomCode"=p_room_code AND t."Status"='ready' AND t."ExpiresAt">now();
  IF NOT FOUND THEN RAISE EXCEPTION 'P120_INVALID_TOKEN'; END IF;
  SELECT * INTO v_offer FROM public."TblP120Offer" WHERE "OfferID"=p_offer_id AND "RecipientParticipantID"=participant FOR UPDATE;
  IF NOT FOUND OR v_offer."Status"<>'pending' THEN RAISE EXCEPTION 'P120_OFFER_STATE'; END IF;
  UPDATE public."TblP120Offer" SET "Status"=CASE WHEN p_accept THEN 'accepted' ELSE 'rejected' END,"RespondedAt"=now() WHERE "OfferID"=p_offer_id;
  RETURN jsonb_build_object('offerId',p_offer_id,'status',CASE WHEN p_accept THEN 'accepted' ELSE 'rejected' END);
END;$$;

CREATE OR REPLACE FUNCTION public."P120PrepareOfferUpload"(p_room_code text,p_token_hash text,p_offer_id uuid,p_upload_id uuid,p_files jsonb)
RETURNS jsonb LANGUAGE plpgsql SECURITY INVOKER SET search_path=public,pg_temp AS $$
DECLARE v public."TblP120Transfer"%ROWTYPE; v_offer public."TblP120Offer"%ROWTYPE; sender uuid; item jsonb; v_start int; v_bytes bigint:=0; v_existing bigint;
BEGIN
  SELECT t.* INTO v FROM public."TblP120Transfer" t JOIN public."TblP120Participant" p ON p."TransferID"=t."TransferID" AND p."DeviceTokenHash"=p_token_hash WHERE t."RoomCode"=p_room_code FOR UPDATE OF t;
  IF NOT FOUND THEN RAISE EXCEPTION 'P120_INVALID_TOKEN'; END IF;
  SELECT "ParticipantID" INTO sender FROM public."TblP120Participant" WHERE "TransferID"=v."TransferID" AND "DeviceTokenHash"=p_token_hash;
  IF v."Status"<>'ready' OR v."ExpiresAt"<=now() THEN RAISE EXCEPTION 'P120_ROOM_EXPIRED'; END IF;
  SELECT * INTO v_offer FROM public."TblP120Offer" WHERE "OfferID"=p_offer_id AND "SenderParticipantID"=sender FOR UPDATE;
  IF NOT FOUND OR v_offer."Status"<>'accepted' OR jsonb_array_length(p_files)<>jsonb_array_length(v_offer."Manifest") THEN RAISE EXCEPTION 'P120_OFFER_STATE'; END IF;
  SELECT COALESCE(max("SortOrder")+1,0),COALESCE(sum("DeclaredBytes"),0) INTO v_start,v_existing FROM public."TblP120File" WHERE "TransferID"=v."TransferID" AND "UploadStatus"<>'deleted';
  IF v_start+jsonb_array_length(p_files)>20 THEN RAISE EXCEPTION 'P120_FILE_LIMIT'; END IF;
  IF v_existing+v_offer."DeclaredTotalBytes">104857600 THEN RAISE EXCEPTION 'P120_TOTAL_TOO_LARGE'; END IF;
  FOR item IN SELECT value FROM jsonb_array_elements(p_files) LOOP
    IF (item->>'sortOrder')::integer NOT BETWEEN 0 AND jsonb_array_length(v_offer."Manifest")-1 OR v_offer."Manifest"->((item->>'sortOrder')::integer) IS NULL OR v_offer."Manifest"->((item->>'sortOrder')::integer)->>'name'<>item->>'name' OR (v_offer."Manifest"->((item->>'sortOrder')::integer)->>'size')::bigint<>(item->>'size')::bigint THEN RAISE EXCEPTION 'P120_BAD_REQUEST'; END IF;
    v_bytes:=v_bytes+(item->>'size')::bigint;
    INSERT INTO public."TblP120File"("FileID","TransferID","SortOrder","OriginalFileName","StorageObjectPath","MimeType","DeclaredBytes","UploadStatus","UploadBatchID","OfferID") VALUES((item->>'fileId')::uuid,v."TransferID",v_start+(item->>'sortOrder')::smallint,item->>'name',item->>'path',left(COALESCE(item->>'type','application/octet-stream'),200),(item->>'size')::bigint,'pending',p_upload_id,p_offer_id);
  END LOOP;
  IF v_bytes<>v_offer."DeclaredTotalBytes" THEN RAISE EXCEPTION 'P120_BAD_REQUEST'; END IF;
  UPDATE public."TblP120Offer" SET "Status"='uploading',"UploadBatchID"=p_upload_id WHERE "OfferID"=p_offer_id;
  RETURN jsonb_build_object('offerId',p_offer_id,'uploadId',p_upload_id,'expiresAt',v."ExpiresAt");
END;$$;

CREATE OR REPLACE FUNCTION public."P120CompleteOfferUpload"(p_room_code text,p_token_hash text,p_offer_id uuid,p_upload_id uuid,p_verified jsonb)
RETURNS jsonb LANGUAGE plpgsql SECURITY INVOKER SET search_path=public,pg_temp AS $$
DECLARE v_id uuid; item jsonb; v_count int; v_total bigint;
BEGIN
  SELECT t."TransferID" INTO v_id FROM public."TblP120Transfer" t JOIN public."TblP120Participant" p ON p."TransferID"=t."TransferID" AND p."DeviceTokenHash"=p_token_hash JOIN public."TblP120Offer" o ON o."TransferID"=t."TransferID" AND o."SenderParticipantID"=p."ParticipantID" WHERE t."RoomCode"=p_room_code AND t."Status"='ready' AND t."ExpiresAt">now() AND o."OfferID"=p_offer_id AND o."UploadBatchID"=p_upload_id AND o."Status"='uploading';
  IF NOT FOUND THEN RAISE EXCEPTION 'P120_OFFER_STATE'; END IF;
  SELECT count(*) INTO v_count FROM public."TblP120File" WHERE "OfferID"=p_offer_id AND "UploadBatchID"=p_upload_id AND "UploadStatus"='pending';
  IF v_count<>jsonb_array_length(p_verified) THEN RAISE EXCEPTION 'P120_UPLOAD_INCOMPLETE'; END IF;
  FOR item IN SELECT value FROM jsonb_array_elements(p_verified) LOOP UPDATE public."TblP120File" SET "ActualBytes"=(item->>'actualBytes')::bigint,"UploadStatus"='verified' WHERE "FileID"=(item->>'fileId')::uuid AND "OfferID"=p_offer_id AND "UploadBatchID"=p_upload_id AND "UploadStatus"='pending'; IF NOT FOUND THEN RAISE EXCEPTION 'P120_UPLOAD_INCOMPLETE'; END IF; END LOOP;
  UPDATE public."TblP120Offer" SET "Status"='ready',"CompletedAt"=now() WHERE "OfferID"=p_offer_id;
  SELECT COALESCE(sum("ActualBytes"),0) INTO v_total FROM public."TblP120File" WHERE "TransferID"=v_id AND "UploadStatus"='verified';
  UPDATE public."TblP120Transfer" SET "ActualTotalBytes"=v_total,"ExpectedFileCount"=(SELECT count(*) FROM public."TblP120File" WHERE "TransferID"=v_id AND "UploadStatus"='verified'),"LastActivityAt"=now() WHERE "TransferID"=v_id;
  RETURN jsonb_build_object('offerId',p_offer_id,'status','ready');
END;$$;

CREATE OR REPLACE FUNCTION public."P120CancelOfferUpload"(p_room_code text,p_token_hash text,p_offer_id uuid,p_upload_id uuid)
RETURNS boolean LANGUAGE plpgsql SECURITY INVOKER SET search_path=public,pg_temp AS $$
DECLARE v_id uuid;
BEGIN SELECT o."OfferID" INTO v_id FROM public."TblP120Offer" o JOIN public."TblP120Transfer" t ON t."TransferID"=o."TransferID" JOIN public."TblP120Participant" p ON p."ParticipantID"=o."SenderParticipantID" AND p."DeviceTokenHash"=p_token_hash WHERE t."RoomCode"=p_room_code AND o."OfferID"=p_offer_id AND o."UploadBatchID"=p_upload_id; IF NOT FOUND THEN RETURN false; END IF; DELETE FROM public."TblP120File" WHERE "OfferID"=p_offer_id AND "UploadBatchID"=p_upload_id AND "UploadStatus"='pending'; UPDATE public."TblP120Offer" SET "Status"='cancelled' WHERE "OfferID"=p_offer_id; RETURN true; END;$$;

CREATE OR REPLACE FUNCTION public."P120GetDownloadFileV13"(p_room_code text,p_token_hash text,p_file_id uuid)
RETURNS jsonb LANGUAGE plpgsql SECURITY INVOKER SET search_path=public,pg_temp AS $$
DECLARE v_exp timestamptz; v_name text; v_path text;
BEGIN SELECT t."ExpiresAt",f."OriginalFileName",f."StorageObjectPath" INTO v_exp,v_name,v_path FROM public."TblP120Transfer" t JOIN public."TblP120Participant" p ON p."TransferID"=t."TransferID" AND p."DeviceTokenHash"=p_token_hash JOIN public."TblP120File" f ON f."TransferID"=t."TransferID" AND f."FileID"=p_file_id AND f."UploadStatus"='verified' JOIN public."TblP120Offer" o ON o."OfferID"=f."OfferID" AND o."Status"='ready' WHERE t."RoomCode"=p_room_code AND t."Status"='ready' AND t."ExpiresAt">now(); IF NOT FOUND THEN RAISE EXCEPTION 'P120_FILE_NOT_FOUND'; END IF; RETURN jsonb_build_object('name',v_name,'path',v_path,'expiresAt',v_exp); END;$$;

REVOKE ALL PRIVILEGES ON TABLE public."TblP120Participant",public."TblP120Offer" FROM PUBLIC,anon,authenticated;
GRANT SELECT,INSERT,UPDATE,DELETE ON TABLE public."TblP120Participant",public."TblP120Offer" TO service_role;
REVOKE ALL PRIVILEGES ON FUNCTION public."P120CreateTwoDeviceRoom"(uuid,text,text,text),public."P120JoinTwoDeviceRoom"(text,text,text),public."P120SyncTwoDeviceRoom"(text,text),public."P120UpdateNoteV13"(text,text,text,bigint),public."P120CreateOffer"(text,text,uuid,jsonb,bigint),public."P120RespondOffer"(text,text,uuid,boolean),public."P120PrepareOfferUpload"(text,text,uuid,uuid,jsonb),public."P120CompleteOfferUpload"(text,text,uuid,uuid,jsonb),public."P120CancelOfferUpload"(text,text,uuid,uuid),public."P120GetDownloadFileV13"(text,text,uuid) FROM PUBLIC,anon,authenticated;
GRANT EXECUTE ON FUNCTION public."P120CreateTwoDeviceRoom"(uuid,text,text,text),public."P120JoinTwoDeviceRoom"(text,text,text),public."P120SyncTwoDeviceRoom"(text,text),public."P120UpdateNoteV13"(text,text,text,bigint),public."P120CreateOffer"(text,text,uuid,jsonb,bigint),public."P120RespondOffer"(text,text,uuid,boolean),public."P120PrepareOfferUpload"(text,text,uuid,uuid,jsonb),public."P120CompleteOfferUpload"(text,text,uuid,uuid,jsonb),public."P120CancelOfferUpload"(text,text,uuid,uuid),public."P120GetDownloadFileV13"(text,text,uuid) TO service_role;
