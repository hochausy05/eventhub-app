-- Soft lifecycle transitions preserve orders, tickets, payment records and reports.
begin;
alter table public.eh_events drop constraint eh_events_status_check;
alter table public.eh_events add constraint eh_events_status_check
  check (status in ('draft','published','stopped','hidden','cancelled'));
drop policy read_events on public.eh_events;
create policy read_events on public.eh_events for select to authenticated using (
  status in ('published','stopped') or organizer_id = (select auth.uid())::text
  or (select exists(select 1 from public.eh_staff where role='admin'))
  or id in (select event_id from public.eh_tickets where buyer_id=(select auth.uid()))
);
create function public.eh_change_event_lifecycle(p_event text,p_status text,p_expected_version bigint)
returns void language plpgsql security definer set search_path='' as $$
declare actor uuid := auth.uid(); prior public.eh_events%rowtype;
begin
  if actor is null or not exists(select 1 from public.eh_staff where user_id=actor and role='admin')
    then raise exception 'not_allowed'; end if;
  select * into prior from public.eh_events where id=p_event for update;
  if not found then raise exception 'not_allowed'; end if;
  if p_expected_version is null or prior.sync_version <> p_expected_version then raise exception 'event_conflict'; end if;
  if not ((p_status='stopped' and prior.status in ('published','hidden')) or
          (p_status='hidden' and prior.status in ('published','stopped')) or
          (p_status='published' and prior.status='stopped')) then raise exception 'invalid_transition'; end if;
  if p_status='published' and prior.starts_at <= clock_timestamp() then raise exception 'event_started'; end if;
  update public.eh_events set status=p_status where id=p_event;
  -- Preserve the deployment's existing sync strategy; do not opt it in here.
  if to_regprocedure('eventhub_private.touch_event(text,text,boolean)') is null then
    update public.eh_sync set revision=gen_random_uuid() where id;
  else
    execute 'select eventhub_private.touch_event($1,$2,$3)' using p_event,'catalog',true;
  end if;
end; $$;
revoke all on function public.eh_change_event_lifecycle(text,text,bigint) from public,anon;
grant execute on function public.eh_change_event_lifecycle(text,text,bigint) to authenticated;
-- Patch only the relevant checks in the currently deployed functions. Their
-- existing global/per-event sync behavior remains unchanged.
do $migration$
declare definition text; needle text; replacement text;
begin
  select pg_get_functiondef('eventhub_private.save_event(jsonb,boolean)'::regprocedure) into definition;
  needle := '  if staff_role <> ''admin'' and featured <> coalesce(prior.is_featured,false)';
  replacement := '  if not is_new and prior.status in (''stopped'',''hidden'') then raise exception ''event_managed''; end if;' || E'\n' || needle;
  if position(needle in definition)=0 or position(needle in substring(definition from position(needle in definition)+length(needle)))>0 then
    raise exception 'unexpected_save_event_definition';
  end if;
  execute replace(definition,needle,replacement);

  select pg_get_functiondef('eventhub_private.checkin_ticket(text,text)'::regprocedure) into definition;
  needle := 'if ev.status <> ''published'' then raise exception ''event_closed''; end if;';
  replacement := 'if ev.status not in (''published'',''stopped'',''hidden'') then raise exception ''event_closed''; end if;';
  if position(needle in definition)=0 or position(needle in substring(definition from position(needle in definition)+length(needle)))>0 then
    raise exception 'unexpected_checkin_definition';
  end if;
  execute replace(definition,needle,replacement);
end;
$migration$;
commit;
