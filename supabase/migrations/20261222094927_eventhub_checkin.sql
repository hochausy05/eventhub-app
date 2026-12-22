-- Demo online check-in: only an admin or the event's organizer may scan.
begin;
create table public.eh_checkins (
  ticket_id uuid primary key references public.eh_tickets(id),
  event_id text not null references public.eh_events(id),
  checked_in_by uuid not null references auth.users(id),
  checked_in_at timestamptz not null default now()
);
create index eh_checkins_event on public.eh_checkins(event_id);
alter table public.eh_checkins enable row level security;
revoke all on public.eh_checkins from public, anon, authenticated;
grant select on public.eh_checkins to authenticated;
create policy read_checkins on public.eh_checkins for select to authenticated using (
  exists(select 1 from public.eh_tickets t where t.id=ticket_id and t.buyer_id=(select auth.uid()))
  or (select exists(select 1 from public.eh_staff s where s.user_id=(select auth.uid()) and s.role='admin'))
  or ((select exists(select 1 from public.eh_staff s where s.user_id=(select auth.uid()) and s.role='organizer'))
    and exists(select 1 from public.eh_events e where e.id=event_id and e.organizer_id=(select auth.uid())::text))
);
create function eventhub_private.checkin_ticket(p_event text,p_qr text)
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
  update public.eh_sync set revision=gen_random_uuid() where id;
  return jsonb_build_object('status','checked_in','checked_in_at',recorded.checked_in_at);
end; $$;
create function public.eh_checkin_ticket(p_event text,p_qr text) returns jsonb
language sql security invoker set search_path='' as $$ select eventhub_private.checkin_ticket(p_event,p_qr) $$;
revoke execute on function eventhub_private.checkin_ticket(text,text) from public,anon;
revoke execute on function public.eh_checkin_ticket(text,text) from public,anon;
grant execute on function eventhub_private.checkin_ticket(text,text) to authenticated;
grant execute on function public.eh_checkin_ticket(text,text) to authenticated;
commit;
