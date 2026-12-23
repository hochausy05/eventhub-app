begin;
insert into auth.users(id) values
 ('11111111-1111-4111-8111-111111111111'),
 ('22222222-2222-4222-8222-222222222222'),
 ('33333333-3333-4333-8333-333333333333');
insert into public.eh_staff(user_id,role) values ('11111111-1111-4111-8111-111111111111','admin');
insert into public.eh_events(id,organizer_id,organizer_name,title,summary,description,category,venue_name,address,city,starts_at,ends_at,status)
values ('lifecycle-qa','11111111-1111-4111-8111-111111111111','QA','QA','QA','QA','technology','QA','QA','QA',now()+interval '1 day',now()+interval '2 days','published');
insert into public.eh_ticket_types(id,event_id,name,price_vnd,capacity) values ('lifecycle-type','lifecycle-qa','QA',10000,10);
set local role authenticated;
select set_config('request.jwt.claim.sub','22222222-2222-4222-8222-222222222222',true);
select public.eh_book_event('lifecycle-qa','lifecycle-type',2,10000,gen_random_uuid());
select set_config('qa.qr',(select qr_payload from public.eh_tickets where event_id='lifecycle-qa' limit 1),true);
select set_config('qa.vnpay',(public.eh_begin_vnpay('lifecycle-qa','lifecycle-type',1,10000,gen_random_uuid())->>'id'),true);
select set_config('qa.polar',(public.eh_begin_polar('lifecycle-qa','lifecycle-type',2,10000,gen_random_uuid())->>'id'),true);
select set_config('request.jwt.claim.sub','11111111-1111-4111-8111-111111111111',true);
select public.eh_change_event_lifecycle('lifecycle-qa','stopped',(select sync_version from public.eh_events where id='lifecycle-qa'));
select set_config('request.jwt.claim.sub','33333333-3333-4333-8333-333333333333',true);
do $$ begin
 if not exists(select 1 from public.eh_events where id='lifecycle-qa' and status='stopped') then raise exception 'stopped_not_visible'; end if;
 begin perform public.eh_book_event('lifecycle-qa','lifecycle-type',1,10000,gen_random_uuid()); raise exception 'booking_allowed'; exception when raise_exception then if sqlerrm<>'event_closed' then raise; end if; end;
 begin perform public.eh_begin_vnpay('lifecycle-qa','lifecycle-type',1,10000,gen_random_uuid()); raise exception 'vnpay_allowed'; exception when raise_exception then if sqlerrm<>'event_closed' then raise; end if; end;
 begin perform public.eh_begin_polar('lifecycle-qa','lifecycle-type',2,10000,gen_random_uuid()); raise exception 'polar_allowed'; exception when raise_exception then if sqlerrm<>'event_closed' then raise; end if; end;
 begin perform public.eh_change_event_lifecycle('lifecycle-qa','hidden',2); raise exception 'nonadmin_allowed'; exception when raise_exception then if sqlerrm<>'not_allowed' then raise; end if; end;
end $$;
select set_config('request.jwt.claim.sub','11111111-1111-4111-8111-111111111111',true);
do $$ begin
 begin perform public.eh_change_event_lifecycle('lifecycle-qa','hidden',1); raise exception 'stale_allowed'; exception when raise_exception then if sqlerrm<>'event_conflict' then raise; end if; end;
end $$;
do $$ declare e jsonb; v bigint; begin
 select to_jsonb(x),sync_version into e,v from public.eh_events x where id='lifecycle-qa';
 begin perform public.eh_save_event_checked(e || jsonb_build_object('status','draft'),v); raise exception 'edit_bypassed_closure'; exception when raise_exception then if sqlerrm<>'event_managed' then raise; end if; end;
end $$;
select public.eh_change_event_lifecycle('lifecycle-qa','hidden',(select sync_version from public.eh_events where id='lifecycle-qa'));
reset role;
update public.eh_polar_payments set checkout_id='44444444-4444-4444-8444-444444444444' where id=current_setting('qa.polar')::uuid;
do $$ declare a jsonb; b jsonb; begin
 a:=public.eh_finish_vnpay(current_setting('qa.vnpay')::uuid,1000000,true,'qa-vnpay');
 b:=public.eh_finish_polar(current_setting('qa.polar')::uuid,20000,true,'qa-polar','44444444-4444-4444-8444-444444444444');
 if a->>'code'<>'00' or b->>'code'<>'00' then raise exception 'pending_payment_cannot_finish'; end if;
end $$;
set local role authenticated;
do $$ declare r jsonb; begin
 r:=public.eh_checkin_ticket('lifecycle-qa',current_setting('qa.qr'));
 if r->>'status'<>'checked_in' then raise exception 'hidden_checkin_failed'; end if;
 if (select count(*) from public.eh_bookings where event_id='lifecycle-qa')<>3 then raise exception 'booking_not_preserved'; end if;
 if (select sum(total_vnd) from public.eh_bookings where event_id='lifecycle-qa')<>50000 then raise exception 'revenue_not_preserved'; end if;
end $$;
select set_config('request.jwt.claim.sub','33333333-3333-4333-8333-333333333333',true);
do $$ begin if exists(select 1 from public.eh_events where id='lifecycle-qa') then raise exception 'hidden_visible_to_stranger'; end if; end $$;
select set_config('request.jwt.claim.sub','22222222-2222-4222-8222-222222222222',true);
do $$ begin if not exists(select 1 from public.eh_events where id='lifecycle-qa' and status='hidden') then raise exception 'ticket_owner_cannot_view'; end if; end $$;
select set_config('request.jwt.claim.sub','11111111-1111-4111-8111-111111111111',true);
select public.eh_change_event_lifecycle('lifecycle-qa','stopped',(select sync_version from public.eh_events where id='lifecycle-qa'));
select public.eh_change_event_lifecycle('lifecycle-qa','published',(select sync_version from public.eh_events where id='lifecycle-qa'));
rollback;
select 'event lifecycle transaction tests passed' as result;
