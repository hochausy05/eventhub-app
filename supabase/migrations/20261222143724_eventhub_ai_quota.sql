-- A bounded, per-account budget protects the server-side Gemini key.
begin;
create table public.eh_ai_usage (
  user_id uuid primary key references auth.users(id) on delete cascade,
  minute_start timestamptz not null default now(),
  minute_count integer not null default 0,
  day_start timestamptz not null default now(),
  day_count integer not null default 0
);
alter table public.eh_ai_usage enable row level security;
revoke all on public.eh_ai_usage from public, anon, authenticated;
create function public.eh_consume_ai_quota() returns void
language plpgsql security definer set search_path='' as $$
declare
  actor uuid := auth.uid();
  entry public.eh_ai_usage%rowtype;
  now_at timestamptz := clock_timestamp();
begin
  if actor is null then raise exception 'not_allowed'; end if;
  insert into public.eh_ai_usage(user_id) values(actor) on conflict do nothing;
  select * into strict entry from public.eh_ai_usage where user_id=actor for update;
  if entry.minute_start <= now_at - interval '1 minute' then
    entry.minute_start := now_at; entry.minute_count := 0;
  end if;
  if entry.day_start <= now_at - interval '1 day' then
    entry.day_start := now_at; entry.day_count := 0;
  end if;
  if entry.minute_count >= 5 or entry.day_count >= 30 then
    raise exception 'ai_rate_limited';
  end if;
  update public.eh_ai_usage set minute_start=entry.minute_start,
    minute_count=entry.minute_count+1, day_start=entry.day_start,
    day_count=entry.day_count+1 where user_id=actor;
end; $$;
revoke all on function public.eh_consume_ai_quota() from public, anon;
grant execute on function public.eh_consume_ai_quota() to authenticated;
commit;
