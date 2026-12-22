-- Run as postgres in the SQL Editor. All identities and changes roll back.
begin;
do $$
declare
  staff uuid := gen_random_uuid();
  buyer uuid := gen_random_uuid();
  other_user uuid := gen_random_uuid();
begin
  insert into auth.users(id) values (staff),(buyer),(other_user);
  insert into public.eh_staff(user_id,role) values(staff,'admin');
  perform set_config('eh.staff',staff::text,true);
  perform set_config('eh.buyer',buyer::text,true);
  perform set_config('eh.other',other_user::text,true);
end $$;

set local role authenticated;
do $$
declare
  event_key text := 'evt_demo_' || left(md5(gen_random_uuid()::text),24);
  type_key text := 'tkt_demo_' || left(md5(gen_random_uuid()::text),24);
  e jsonb;
  token uuid := gen_random_uuid();
  receipt jsonb;
  initial_revision uuid;
begin
  perform set_config('request.jwt.claim.sub',current_setting('eh.staff'),true);
  if has_table_privilege('authenticated','public.eh_staff','INSERT')
    or has_table_privilege('authenticated','public.eh_bookings','INSERT')
    or has_table_privilege('authenticated','public.eh_ticket_types','UPDATE')
    or has_function_privilege('anon','public.eh_book_event(text,text,integer,integer,uuid)','EXECUTE')
    then raise exception 'unexpected privileges'; end if;
  e := jsonb_build_object('id',event_key,'title','Test','summary','Summary','description','Details',
    'category','music','venue_name','Stage','address','Venue','city','Da Nang',
    'starts_at',now()+interval '7 days','ends_at',now()+interval '8 days','status','draft',
    'ticket_types',jsonb_build_array(jsonb_build_object('id',type_key,'name','Test','price_vnd',120000,'capacity',2)));
  perform public.eh_save_event(e,true);
  select booking_revision into strict initial_revision from public.eh_event_sync where event_id=event_key;
  perform set_config('request.jwt.claim.sub',current_setting('eh.buyer'),true);
  if exists(select from public.eh_events where id=event_key) or exists(select from public.eh_staff)
    or exists(select from public.eh_ticket_types where id=type_key)
    then raise exception 'draft or role visible'; end if;
  e:=e||'{"status":"published"}'::jsonb;
  begin
    perform public.eh_save_event(e,false);
    raise exception 'buyer could edit';
  exception when raise_exception then if sqlerrm <> 'not_allowed' then raise; end if; end;
  perform set_config('request.jwt.claim.sub',current_setting('eh.staff'),true);
  perform public.eh_save_event(e,false);
  perform set_config('request.jwt.claim.sub',current_setting('eh.buyer'),true);
  if not exists(select from public.eh_ticket_types where id=type_key)
    then raise exception 'published ticket type hidden'; end if;
  begin
    perform public.eh_book_event(event_key,type_key,5,120000,token);
    raise exception 'quantity limit missing';
  exception when raise_exception then if sqlerrm <> 'invalid_booking' then raise; end if; end;
  begin
    perform public.eh_book_event(event_key,type_key,2,0,token);
    raise exception 'price check missing';
  exception when raise_exception then if sqlerrm <> 'ticket_changed' then raise; end if; end;
  receipt := public.eh_book_event(event_key,type_key,2,120000,token);
  if receipt is distinct from public.eh_book_event(event_key,type_key,2,120000,token)
    or (select count(distinct qr_payload) from public.eh_tickets where event_id=event_key)<>2
    or (select count(*) from public.eh_bookings where event_id=event_key)<>1
    or (select reserved from public.eh_ticket_types where id=type_key) is distinct from 2
    then raise exception 'receipt, ticket or stock mismatch'; end if;
  perform set_config('request.jwt.claim.sub',current_setting('eh.other'),true);
  if exists(select from public.eh_bookings where event_id=event_key)
    or exists(select from public.eh_tickets where event_id=event_key) then raise exception 'buyer leak'; end if;
  begin
    perform public.eh_book_event(event_key,type_key,1,120000,gen_random_uuid());
    raise exception 'oversell';
  exception when raise_exception then if sqlerrm <> 'sold_out' then raise; end if; end;
  perform set_config('request.jwt.claim.sub',current_setting('eh.staff'),true);
  if (select sum(total_vnd) from public.eh_bookings where event_id=event_key) is distinct from 240000
    or exists(select from public.eh_tickets where event_id=event_key)
    or (select booking_revision from public.eh_event_sync where event_id=event_key) is not distinct from initial_revision
    then raise exception 'admin report, QR privacy or revision failed'; end if;
end $$;
rollback;
select 'passed' as checks, (select count(*) from public.eh_staff) as staff,
  (select count(*) from public.eh_events) as events, (select count(*) from public.eh_bookings) as bookings;
