-- Shared EventHub catalog. Only the two validated RPCs modify app data.
begin;
create schema if not exists eventhub_private;
revoke all on schema eventhub_private from public, anon;
grant usage on schema eventhub_private to authenticated;

create table public.eh_staff (
  user_id uuid primary key references auth.users(id) on delete cascade,
  role text not null check (role in ('admin','organizer'))
);
create table public.eh_events (
  id text primary key,
  organizer_id text not null,
  organizer_name text not null,
  title text not null check (length(btrim(title)) between 1 and 300),
  summary text not null check (length(btrim(summary)) between 1 and 1000),
  description text not null check (length(btrim(description)) between 1 and 20000),
  category text not null check (category in ('technology','music','workshop','community','education','arts','foodLifestyle','entertainment')),
  venue_name text not null check (btrim(venue_name) <> ''),
  address text not null check (btrim(address) <> ''),
  city text not null check (btrim(city) <> ''),
  starts_at timestamptz not null,
  ends_at timestamptz not null check (ends_at > starts_at),
  banner_asset_path text check (banner_asset_path ~ '^assets/images/events/[a-z0-9-]+[.]png$'),
  is_featured boolean not null default false,
  status text not null check (status in ('draft','published','cancelled'))
);
create index eh_event_owner on public.eh_events(organizer_id);
create index eh_event_list on public.eh_events(status,starts_at);

create table public.eh_ticket_types (
  id text primary key,
  event_id text not null references public.eh_events(id),
  name text not null check (btrim(name) <> ''),
  price_vnd integer not null check (price_vnd >= 0),
  capacity integer not null check (capacity > 0),
  sold_quantity integer not null default 0 check (sold_quantity >= 0),
  reserved integer not null default 0 check (reserved >= 0 and sold_quantity + reserved <= capacity),
  unique (event_id,id)
);
create table public.eh_bookings (
  id uuid primary key default gen_random_uuid(),
  buyer_id uuid not null references auth.users(id),
  request_id uuid not null,
  event_id text not null,
  ticket_type_id text not null,
  quantity integer not null check (quantity between 1 and 4),
  unit_price_vnd integer not null check (unit_price_vnd >= 0),
  total_vnd bigint generated always as (unit_price_vnd::bigint * quantity) stored,
  created_at timestamptz not null default now(),
  unique (buyer_id,request_id),
  foreign key (event_id,ticket_type_id) references public.eh_ticket_types(event_id,id)
);
create index eh_orders_event on public.eh_bookings(event_id,ticket_type_id);
create index eh_orders_time on public.eh_bookings(created_at desc,id);
create table public.eh_tickets (
  id uuid primary key default gen_random_uuid(),
  booking_id uuid not null references public.eh_bookings(id),
  buyer_id uuid not null references auth.users(id),
  event_id text not null,
  ticket_type_id text not null,
  qr_payload text not null unique default ('eventhub-demo:v1:' || gen_random_uuid()::text),
  created_at timestamptz not null default now()
);
create index eh_tickets_owner on public.eh_tickets(buyer_id,event_id);
create index eh_tickets_booking on public.eh_tickets(booking_id);

-- Realtime publishes a change marker only. Reload actual rows under RLS.
create table public.eh_sync (
  id boolean primary key default true check (id),
  revision uuid not null default gen_random_uuid()
);
insert into public.eh_sync default values;
alter publication supabase_realtime add table public.eh_sync;

alter table public.eh_staff enable row level security;
alter table public.eh_events enable row level security;
alter table public.eh_ticket_types enable row level security;
alter table public.eh_bookings enable row level security;
alter table public.eh_tickets enable row level security;
alter table public.eh_sync enable row level security;
revoke all on public.eh_staff,public.eh_events,public.eh_ticket_types,public.eh_bookings,public.eh_tickets,public.eh_sync from public, anon, authenticated;
grant select on public.eh_staff,public.eh_events,public.eh_ticket_types,public.eh_bookings,public.eh_tickets,public.eh_sync to authenticated;

create policy staff_self on public.eh_staff for select to authenticated using (user_id = (select auth.uid()));
create policy own_tickets on public.eh_tickets for select to authenticated using (buyer_id = (select auth.uid()));
create policy read_events on public.eh_events for select to authenticated using (
  status = 'published' or organizer_id = (select auth.uid())::text
  or (select exists(select 1 from public.eh_staff where role = 'admin'))
  or id in (select event_id from public.eh_tickets where buyer_id = (select auth.uid()))
);
create policy read_types on public.eh_ticket_types for select to authenticated using (
  exists(select 1 from public.eh_events e where e.id=event_id)
);
create policy read_orders on public.eh_bookings for select to authenticated using (
  buyer_id = (select auth.uid())
  or (select exists(select 1 from public.eh_staff where role='admin'))
  or ((select exists(select 1 from public.eh_staff where role='organizer'))
    and event_id in (select id from public.eh_events where organizer_id=(select auth.uid())::text))
);
create policy read_marker on public.eh_sync for select to authenticated using ((select auth.uid()) is not null);

create function eventhub_private.save_event(e jsonb, is_new boolean)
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
  update public.eh_sync set revision=gen_random_uuid() where id;
end; $$;

create function eventhub_private.book_event(p_event text,p_type text,p_quantity integer,p_price integer,p_request uuid)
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
  update public.eh_sync set revision=gen_random_uuid() where id;
  return receipt;
end; $$;

create function public.eh_save_event(e jsonb,is_new boolean) returns void
language sql security invoker set search_path='' as $$ select eventhub_private.save_event(e,is_new) $$;
create function public.eh_book_event(p_event text,p_type text,p_quantity integer,p_price integer,p_request uuid)
returns jsonb language sql security invoker set search_path='' as $$
  select to_jsonb(eventhub_private.book_event(p_event,p_type,p_quantity,p_price,p_request))
$$;
revoke execute on all functions in schema eventhub_private from public,anon;
grant execute on all functions in schema eventhub_private to authenticated;
revoke execute on function public.eh_save_event(jsonb,boolean),public.eh_book_event(text,text,int,int,uuid) from public,anon;
grant execute on function public.eh_save_event(jsonb,boolean),public.eh_book_event(text,text,int,int,uuid) to authenticated;
commit;
