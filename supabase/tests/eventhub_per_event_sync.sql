-- Run after all migrations. Test identities, events and purchases roll back.
begin;
do $$
declare admin_id uuid:=gen_random_uuid(); buyer_id uuid:=gen_random_uuid(); other_id uuid:=gen_random_uuid();
begin
 insert into auth.users(id) values(admin_id),(buyer_id),(other_id);
 insert into public.eh_staff(user_id,role) values(admin_id,'admin');
 perform set_config('qa.admin',admin_id::text,true);
 perform set_config('qa.buyer',buyer_id::text,true);
 perform set_config('qa.other',other_id::text,true);
end $$;
set local role authenticated;
do $$
declare
 e1 text:='evt_demo_'||left(replace(gen_random_uuid()::text,'-',''),24);
 e2 text:='evt_demo_'||left(replace(gen_random_uuid()::text,'-',''),24);
 t1 text:='tkt_demo_'||left(replace(gen_random_uuid()::text,'-',''),24);
 t2 text:='tkt_demo_'||left(replace(gen_random_uuid()::text,'-',''),24);
 data jsonb; result jsonb; code text; token uuid:=gen_random_uuid();
 before_event public.eh_event_sync%rowtype; after_event public.eh_event_sync%rowtype;
 other_event public.eh_event_sync%rowtype; before_user public.eh_user_sync%rowtype;
begin
 perform set_config('request.jwt.claim.sub',current_setting('qa.admin'),true);
 data:=jsonb_build_object('id',e1,'title','Sync','summary','Sync','description','Sync',
   'category','music','venue_name','Hall','address','Street','city','City',
   'starts_at',now()+interval '7 days','ends_at',now()+interval '8 days','status','draft',
   'ticket_types',jsonb_build_array(jsonb_build_object('id',t1,'name','Seat','price_vnd',10,'capacity',4)));
 perform public.eh_save_event(data,true);
 perform set_config('request.jwt.claim.sub',current_setting('qa.other'),true);
 if exists(select from public.eh_event_sync where event_id=e1) then raise exception 'draft marker leaked'; end if;
 perform set_config('request.jwt.claim.sub',current_setting('qa.admin'),true);
 select * into strict before_event from public.eh_event_sync where event_id=e1;
 perform public.eh_save_event(data||'{"status":"published"}'::jsonb,false);
 select * into strict after_event from public.eh_event_sync where event_id=e1;
 if before_event.catalog_revision=after_event.catalog_revision or not after_event.ever_public
   or before_event.booking_revision<>after_event.booking_revision then raise exception 'catalog revisions wrong'; end if;
 perform public.eh_save_event(data||jsonb_build_object('id',e2,'status','published','ticket_types',jsonb_build_array(jsonb_build_object('id',t2,'name','Seat','price_vnd',10,'capacity',4))),true);
 select * into strict other_event from public.eh_event_sync where event_id=e2;
 before_event:=after_event;
 perform set_config('request.jwt.claim.sub',current_setting('qa.buyer'),true);
 result:=public.eh_book_event(e1,t1,1,10,token);
 select * into strict after_event from public.eh_event_sync where event_id=e1;
 select * into strict before_user from public.eh_user_sync where user_id=current_setting('qa.buyer')::uuid;
 if before_event.booking_revision=after_event.booking_revision
   or before_event.catalog_revision<>after_event.catalog_revision
   or before_event.checkin_revision<>after_event.checkin_revision
   or other_event.booking_revision<>(select booking_revision from public.eh_event_sync where event_id=e2)
 then raise exception 'booking revisions wrong'; end if;
 perform public.eh_book_event(e1,t1,1,10,token);
 if after_event.booking_revision<>(select booking_revision from public.eh_event_sync where event_id=e1)
   or before_user.booking_revision<>(select booking_revision from public.eh_user_sync where user_id=current_setting('qa.buyer')::uuid)
 then raise exception 'idempotent booking changed revisions'; end if;
 select qr_payload into strict code from public.eh_tickets where booking_id=(result->>'id')::uuid;
 perform set_config('request.jwt.claim.sub',current_setting('qa.other'),true);
 if exists(select from public.eh_user_sync where user_id=current_setting('qa.buyer')::uuid) then raise exception 'buyer marker leaked'; end if;
 perform set_config('request.jwt.claim.sub',current_setting('qa.admin'),true);
 result:=public.eh_checkin_ticket(e1,code);
 if result->>'status'<>'checked_in' then raise exception 'checkin failed'; end if;
 before_event:=after_event;
 select * into strict after_event from public.eh_event_sync where event_id=e1;
 if before_event.checkin_revision=after_event.checkin_revision
   or before_event.booking_revision<>after_event.booking_revision then raise exception 'checkin revisions wrong'; end if;
 perform set_config('request.jwt.claim.sub',current_setting('qa.buyer'),true);
 if before_user.checkin_revision=(select checkin_revision from public.eh_user_sync where user_id=current_setting('qa.buyer')::uuid)
   or before_user.booking_revision<>(select booking_revision from public.eh_user_sync where user_id=current_setting('qa.buyer')::uuid)
 then raise exception 'buyer checkin revision wrong'; end if;
 perform set_config('request.jwt.claim.sub',current_setting('qa.admin'),true);
 perform public.eh_save_event(data,false);
 perform set_config('request.jwt.claim.sub',current_setting('qa.other'),true);
 if not exists(select from public.eh_event_sync where event_id=e1) then raise exception 'unpublish signal hidden'; end if;
end $$;
rollback;
select 'per-event sync SQL tests passed' as result;
