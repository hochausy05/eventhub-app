-- Run after the check-in migration; temporary test identities are rolled back.
begin;
do $$
declare staff uuid:=gen_random_uuid(); admin_user uuid:=gen_random_uuid(); other_staff uuid:=gen_random_uuid(); buyer uuid:=gen_random_uuid(); other_buyer uuid:=gen_random_uuid();
begin
  insert into auth.users(id) values(staff),(admin_user),(other_staff),(buyer),(other_buyer);
  insert into public.eh_staff(user_id,role) values(staff,'organizer'),(other_staff,'organizer'),(admin_user,'admin');
  perform set_config('qa.admin',admin_user::text,true); perform set_config('qa.staff',staff::text,true); perform set_config('qa.other_staff',other_staff::text,true);
  perform set_config('qa.buyer',buyer::text,true); perform set_config('qa.other_buyer',other_buyer::text,true);
end $$;
set local role authenticated;
do $$
declare
  event_key text:='evt_demo_' || left(replace(gen_random_uuid()::text,'-',''),24);
  type_key text:='tkt_demo_' || left(replace(gen_random_uuid()::text,'-',''),24);
  other_event_key text:='evt_demo_' || left(replace(gen_random_uuid()::text,'-',''),24);
  other_type_key text:='tkt_demo_' || left(replace(gen_random_uuid()::text,'-',''),24);
  event_data jsonb; receipt jsonb; code text; second_code text; checked jsonb; again jsonb;
begin
  if has_table_privilege('authenticated','public.eh_checkins','INSERT')
    or has_function_privilege('anon','public.eh_checkin_ticket(text,text)','EXECUTE') then raise exception 'unexpected privileges'; end if;
  perform set_config('request.jwt.claim.sub',current_setting('qa.staff'),true);
  event_data:=jsonb_build_object('id',event_key,'title','QA check-in','summary','QA','description','QA',
    'category','music','venue_name','Hall','address','Street','city','City',
    'starts_at',now()+interval '7 days','ends_at',now()+interval '8 days','status','published',
    'ticket_types',jsonb_build_array(jsonb_build_object('id',type_key,'name','Standard','price_vnd',120000,'capacity',2)));
  perform public.eh_save_event(event_data,true);
  perform public.eh_save_event(event_data || jsonb_build_object('id',other_event_key,'ticket_types',jsonb_build_array(jsonb_build_object('id',other_type_key,'name','Other','price_vnd',0,'capacity',1))),true);
  perform set_config('request.jwt.claim.sub',current_setting('qa.buyer'),true);
  receipt:=public.eh_book_event(event_key,type_key,2,120000,gen_random_uuid());
  select min(qr_payload),max(qr_payload) into strict code,second_code from public.eh_tickets where booking_id=(receipt->>'id')::uuid;
  begin
    perform public.eh_checkin_ticket(event_key,code); raise exception 'attendee could check in';
  exception when raise_exception then if sqlerrm <> 'not_allowed' then raise; end if; end;
  perform set_config('request.jwt.claim.sub',current_setting('qa.other_staff'),true);
  begin
    perform public.eh_checkin_ticket(event_key,code); raise exception 'other organizer could check in';
  exception when raise_exception then if sqlerrm <> 'not_allowed' then raise; end if; end;
  perform set_config('request.jwt.claim.sub',current_setting('qa.staff'),true);
  if public.eh_checkin_ticket(event_key,'not-a-ticket')->>'status'<>'invalid' then raise exception 'invalid accepted'; end if;
  if public.eh_checkin_ticket(other_event_key,code)->>'status'<>'invalid' then raise exception 'wrong event accepted'; end if;
  checked:=public.eh_checkin_ticket(event_key,code);
  again:=public.eh_checkin_ticket(event_key,code);
  if checked->>'status'<>'checked_in' or again->>'status'<>'already_checked_in'
    or checked->>'checked_in_at' is distinct from again->>'checked_in_at'
    or (select count(*) from public.eh_checkins where event_id=event_key)<>1
    then raise exception 'duplicate check-in or timestamp error'; end if;
  perform set_config('request.jwt.claim.sub',current_setting('qa.admin'),true);
  if public.eh_checkin_ticket(event_key,second_code)->>'status'<>'checked_in' then raise exception 'admin could not check in'; end if;
  if (select count(*) from public.eh_checkins where event_id=event_key)<>2 then raise exception 'admin check-in count incorrect'; end if;
  perform set_config('request.jwt.claim.sub',current_setting('qa.buyer'),true);
  if (select count(*) from public.eh_checkins where event_id=event_key)<>2 then raise exception 'buyer cannot read own check-in'; end if;
  perform set_config('request.jwt.claim.sub',current_setting('qa.other_buyer'),true);
  if exists(select from public.eh_checkins where event_id=event_key) then raise exception 'check-in visible to another attendee'; end if;
end $$;
rollback;
select 'check-in SQL tests passed' as result;
