-- Per-event change markers and private per-buyer markers. The old eh_sync
-- table remains for rollback, but old app builds must be upgraded at cutover.
begin;
create table public.eh_event_sync (
 event_id text primary key references public.eh_events(id),
 ever_public boolean not null default false,
 catalog_revision uuid not null default gen_random_uuid(),
 booking_revision uuid not null default gen_random_uuid(),
 checkin_revision uuid not null default gen_random_uuid()
);
create table public.eh_user_sync (
 user_id uuid primary key references auth.users(id) on delete cascade,
 booking_revision uuid not null default gen_random_uuid(),
 checkin_revision uuid not null default gen_random_uuid()
);
insert into public.eh_event_sync(event_id,ever_public)
 select id,status='published' from public.eh_events;
alter table public.eh_event_sync enable row level security;
alter table public.eh_user_sync enable row level security;
revoke all on public.eh_event_sync,public.eh_user_sync from public,anon,authenticated;
grant select on public.eh_event_sync,public.eh_user_sync to authenticated;
-- Keep markers for formerly public events visible so unpublishing propagates.
-- Never-published draft markers remain subject to the event's existing RLS.
create policy read_event_sync on public.eh_event_sync for select to authenticated using (
 ever_public or exists(select 1 from public.eh_events e where e.id=event_id)
);
create policy read_user_sync on public.eh_user_sync for select to authenticated using (
 user_id=(select auth.uid())
);
alter publication supabase_realtime add table public.eh_event_sync;
alter publication supabase_realtime add table public.eh_user_sync;
create function eventhub_private.touch_event(p_event text,p_kind text,p_public boolean)
returns void language plpgsql security definer set search_path='' as $$
begin
 insert into public.eh_event_sync(event_id,ever_public) values(p_event,coalesce(p_public,false))
 on conflict(event_id) do update set
 ever_public=public.eh_event_sync.ever_public or excluded.ever_public,
 catalog_revision=case when p_kind='catalog' then gen_random_uuid() else public.eh_event_sync.catalog_revision end,
 booking_revision=case when p_kind='booking' then gen_random_uuid() else public.eh_event_sync.booking_revision end,
 checkin_revision=case when p_kind='checkin' then gen_random_uuid() else public.eh_event_sync.checkin_revision end;
end; $$;
create function eventhub_private.touch_user(p_user uuid,p_kind text)
returns void language plpgsql security definer set search_path='' as $$
begin
 insert into public.eh_user_sync(user_id) values(p_user)
 on conflict(user_id) do update set
 booking_revision=case when p_kind='booking' then gen_random_uuid() else public.eh_user_sync.booking_revision end,
 checkin_revision=case when p_kind='checkin' then gen_random_uuid() else public.eh_user_sync.checkin_revision end;
end; $$;
revoke all on function eventhub_private.touch_event(text,text,boolean),eventhub_private.touch_user(uuid,text) from public,anon,authenticated;
create or replace function eventhub_private.save_event(e jsonb, is_new boolean)
returns void language plpgsql security definer set search_path = '' as $$
declare
  actor uuid := auth.uid();
  staff_role text;
  prior public.eh_events%rowtype;
  item jsonb;
  start_time timestamptz := (e->>'starts_at')::timestamptz;
  featured boolean := coalesce((e->>'is_featured')::boolean,false);
begin
  select role into staff_role from public.eh_staff where user_id=actor;
  if actor is null or staff_role is null then raise exception 'not_allowed'; end if;
  if e->>'status' not in ('draft','published') then raise exception 'invalid_status'; end if;
  if not is_new then
    select * into prior from public.eh_events where id=e->>'id' for update;
    if not found or (staff_role <> 'admin' and prior.organizer_id <> actor::text)
      then raise exception 'not_allowed'; end if;
  end if;
  if staff_role <> 'admin' and featured <> coalesce(prior.is_featured,false)
    then raise exception 'not_allowed'; end if;
  if e->>'status'='published' and start_time<=clock_timestamp() and
    (is_new or prior.status <> 'published' or start_time <> prior.starts_at)
    then raise exception 'event_started'; end if;
  if is_new then
    if e->>'id' !~ '^evt_demo_[a-zA-Z0-9_-]{24}$' or jsonb_array_length(e->'ticket_types') is distinct from 1
      then raise exception 'invalid_event'; end if;
    insert into public.eh_events(id,organizer_id,organizer_name,title,summary,description,category,venue_name,address,city,starts_at,ends_at,banner_asset_path,is_featured,status)
    values (e->>'id',actor::text,'Ban tổ chức EventHub',e->>'title',e->>'summary',e->>'description',e->>'category',
      e->>'venue_name',e->>'address',e->>'city',start_time,(e->>'ends_at')::timestamptz,e->>'banner_asset_path',featured,e->>'status');
    item := e->'ticket_types'->0;
    insert into public.eh_ticket_types(id,event_id,name,price_vnd,capacity)
    values (item->>'id',e->>'id',item->>'name',(item->>'price_vnd')::int,(item->>'capacity')::int);
  else
    update public.eh_events set title=e->>'title',summary=e->>'summary',description=e->>'description',
      category=e->>'category',venue_name=e->>'venue_name',address=e->>'address',city=e->>'city',
      starts_at=start_time,ends_at=(e->>'ends_at')::timestamptz,banner_asset_path=e->>'banner_asset_path',
      is_featured=featured,status=e->>'status' where id=prior.id;
  end if;
  perform eventhub_private.touch_event(e->>'id','catalog', e->>'status' = 'published');
end; $$;
create or replace function eventhub_private.book_event(p_event text,p_type text,p_quantity integer,p_price integer,p_request uuid)
returns public.eh_bookings language plpgsql security definer set search_path = '' as $$
declare
  actor uuid := auth.uid();
  ev public.eh_events%rowtype;
  ticket public.eh_ticket_types%rowtype;
  receipt public.eh_bookings%rowtype;
begin
  if actor is null or p_request is null or p_quantity is null or p_quantity not between 1 and 4
    then raise exception 'invalid_booking'; end if;
  perform pg_advisory_xact_lock(hashtextextended(actor::text || p_request::text,0));
  select * into receipt from public.eh_bookings where buyer_id=actor and request_id=p_request;
  if found then
    if (receipt.event_id,receipt.ticket_type_id,receipt.quantity,receipt.unit_price_vnd)
      is distinct from (p_event,p_type,p_quantity,p_price) then raise exception 'request_mismatch'; end if;
    return receipt;
  end if;
  select * into ev from public.eh_events where id=p_event for share;
  if not found or ev.status <> 'published' then raise exception 'event_closed'; end if;
  select * into ticket from public.eh_ticket_types where id=p_type and event_id=p_event for update;
  if not found or ticket.price_vnd is distinct from p_price then raise exception 'ticket_changed'; end if;
  if ev.starts_at <= clock_timestamp() then raise exception 'event_closed'; end if;
  if ticket.sold_quantity + ticket.reserved + p_quantity > ticket.capacity then raise exception 'sold_out'; end if;
  update public.eh_ticket_types set reserved=reserved+p_quantity where id=p_type;
  insert into public.eh_bookings(buyer_id,request_id,event_id,ticket_type_id,quantity,unit_price_vnd)
  values (actor,p_request,p_event,p_type,p_quantity,ticket.price_vnd) returning * into receipt;
  insert into public.eh_tickets(booking_id,buyer_id,event_id,ticket_type_id)
    select receipt.id,actor,p_event,p_type from generate_series(1,p_quantity);
  perform eventhub_private.touch_event(p_event,'booking',true);
  perform eventhub_private.touch_user(actor,'booking');
  return receipt;
end; $$;
create or replace function eventhub_private.checkin_ticket(p_event text,p_qr text)
returns jsonb language plpgsql security definer set search_path='' as $$
declare
  actor uuid := auth.uid();
  staff_role text;
  ev public.eh_events%rowtype;
  ticket public.eh_tickets%rowtype;
  recorded public.eh_checkins%rowtype;
begin
  select role into staff_role from public.eh_staff where user_id=actor;
  select * into ev from public.eh_events where id=p_event;
  if actor is null or staff_role is null or not found
    or (staff_role <> 'admin' and (staff_role <> 'organizer' or ev.organizer_id <> actor::text))
    then raise exception 'not_allowed'; end if;
  if ev.status <> 'published' then raise exception 'event_closed'; end if;
  if p_qr is null or length(p_qr)>256 then return jsonb_build_object('status','invalid'); end if;
  select * into ticket from public.eh_tickets where event_id=p_event and qr_payload=p_qr for update;
  if not found then return jsonb_build_object('status','invalid'); end if;
  select * into recorded from public.eh_checkins where ticket_id=ticket.id;
  if found then return jsonb_build_object('status','already_checked_in','checked_in_at',recorded.checked_in_at); end if;
  insert into public.eh_checkins(ticket_id,event_id,checked_in_by)
    values(ticket.id,ev.id,actor) returning * into recorded;
  perform eventhub_private.touch_event(p_event,'checkin',true);
  perform eventhub_private.touch_user(ticket.buyer_id,'checkin');
  return jsonb_build_object('status','checked_in','checked_in_at',recorded.checked_in_at);
end; $$;
commit;
