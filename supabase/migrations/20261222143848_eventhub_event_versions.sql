-- Optimistic concurrency for hosted edits; old clients continue to work.
begin;
alter table public.eh_events add column sync_version bigint not null default 1;
create function eventhub_private.increment_event_version() returns trigger
language plpgsql set search_path='' as $$
begin
  new.sync_version := old.sync_version + 1;
  return new;
end; $$;
create trigger eh_event_version before update on public.eh_events
for each row execute function eventhub_private.increment_event_version();
create function eventhub_private.save_event_checked(e jsonb, expected_version bigint)
returns void language plpgsql security definer set search_path='' as $$
declare actor uuid := auth.uid(); staff_role text; prior public.eh_events%rowtype;
begin
  select role into staff_role from public.eh_staff where user_id=actor;
  if actor is null or staff_role is null then raise exception 'not_allowed'; end if;
  select * into prior from public.eh_events where id=e->>'id' for update;
  if not found or (staff_role <> 'admin' and prior.organizer_id <> actor::text) then
    raise exception 'not_allowed';
  end if;
  if expected_version is null or prior.sync_version <> expected_version then
    raise exception 'event_conflict';
  end if;
  perform eventhub_private.save_event(e,false);
end; $$;
create function public.eh_save_event_checked(e jsonb,expected_version bigint)
returns void language sql security invoker set search_path='' as $$
  select eventhub_private.save_event_checked(e,expected_version)
$$;
revoke all on function eventhub_private.increment_event_version() from public,anon,authenticated;
revoke all on function eventhub_private.save_event_checked(jsonb,bigint),public.eh_save_event_checked(jsonb,bigint) from public,anon;
grant execute on function eventhub_private.save_event_checked(jsonb,bigint),public.eh_save_event_checked(jsonb,bigint) to authenticated;
commit;
