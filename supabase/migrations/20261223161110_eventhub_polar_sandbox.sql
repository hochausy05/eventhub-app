begin;
-- Sandbox reservations are separate from confirmed bookings and never contain secrets.
create table public.eh_polar_payments (
 id uuid primary key default gen_random_uuid(),
 buyer_id uuid not null references auth.users(id),
 request_id uuid not null,
 event_id text not null,
 ticket_type_id text not null,
 quantity integer not null check(quantity between 1 and 4),
 unit_price_vnd integer not null check(unit_price_vnd > 0),
 amount_vnd bigint not null check(amount_vnd >= 20000),
 checkout_id text unique,
 checkout_url text,
 checkout_claimed_until timestamptz,
 checkout_claim_token uuid,
 status text not null default 'pending' check(status in ('pending','paid','failed','expired','needs_review')),
 booking_id uuid references public.eh_bookings(id),
 polar_order_id text unique,
 created_at timestamptz not null default now(),
 expires_at timestamptz not null default (now()+interval '15 minutes'),
 completed_at timestamptz,
 unique(buyer_id,request_id),
 foreign key(event_id,ticket_type_id) references public.eh_ticket_types(event_id,id)
);
create index eh_polar_expiry on public.eh_polar_payments(expires_at) where status='pending';
alter table public.eh_polar_payments enable row level security;
revoke all on public.eh_polar_payments from public,anon,authenticated;
grant select on public.eh_polar_payments to authenticated;
create policy eh_polar_own on public.eh_polar_payments for select to authenticated using (buyer_id=(select auth.uid()));

-- Lock each intent first, then its ticket type; callback uses the same order.
create function eventhub_private.expire_polar() returns integer
language plpgsql security definer set search_path='' as $$
declare p public.eh_polar_payments%rowtype; n integer:=0;
begin
 for p in select * from public.eh_polar_payments where status='pending' and expires_at <= clock_timestamp()
   order by ticket_type_id,id for update skip locked limit 100 loop
   update public.eh_ticket_types set reserved=reserved-p.quantity where id=p.ticket_type_id;
   update public.eh_polar_payments set status='expired',completed_at=clock_timestamp() where id=p.id;
   n:=n+1;
 end loop;
 if n>0 then update public.eh_sync set revision=gen_random_uuid() where id; end if;
 return n;
end; $$;
revoke all on function eventhub_private.expire_polar() from public,anon,authenticated;

create function public.eh_begin_polar(p_event text,p_type text,p_quantity integer,p_price integer,p_request uuid)
returns jsonb language plpgsql security definer set search_path='' as $$
declare actor uuid:=auth.uid(); ev public.eh_events%rowtype; t public.eh_ticket_types%rowtype; p public.eh_polar_payments%rowtype;
begin
 if actor is null or p_request is null or p_quantity not between 1 and 4 or p_quantity is null then raise exception 'invalid_booking'; end if;
 perform pg_advisory_xact_lock(hashtextextended(actor::text||p_request::text,0));
 select * into p from public.eh_polar_payments where buyer_id=actor and request_id=p_request;
 if found then
   if (p.event_id,p.ticket_type_id,p.quantity,p.unit_price_vnd) is distinct from (p_event,p_type,p_quantity,p_price) then raise exception 'request_mismatch'; end if;
   return jsonb_build_object('id',p.id,'status',p.status,'amount_vnd',p.amount_vnd,'expires_at',p.expires_at);
 end if;
 perform eventhub_private.expire_polar();
 if (select count(*) from public.eh_polar_payments where buyer_id=actor and status='pending') >= 3 then raise exception 'too_many_pending'; end if;
 select * into ev from public.eh_events where id=p_event for share;
 if not found or ev.status<>'published' or ev.starts_at<=clock_timestamp() then raise exception 'event_closed'; end if;
 select * into t from public.eh_ticket_types where id=p_type and event_id=p_event for update;
 if not found or p_price is null or t.price_vnd<>p_price then raise exception 'ticket_changed'; end if;
 if t.price_vnd::bigint*p_quantity < 20000 then raise exception 'polar_minimum'; end if;
 if t.sold_quantity+t.reserved+p_quantity>t.capacity then raise exception 'sold_out'; end if;
 update public.eh_ticket_types set reserved=reserved+p_quantity where id=t.id;
 insert into public.eh_polar_payments(buyer_id,request_id,event_id,ticket_type_id,quantity,unit_price_vnd,amount_vnd)
 values(actor,p_request,p_event,p_type,p_quantity,t.price_vnd,t.price_vnd::bigint*p_quantity) returning * into p;
 update public.eh_sync set revision=gen_random_uuid() where id;
 return jsonb_build_object('id',p.id,'status',p.status,'amount_vnd',p.amount_vnd,'expires_at',p.expires_at);
end; $$;
revoke all on function public.eh_begin_polar(text,text,integer,integer,uuid) from public,anon;
grant execute on function public.eh_begin_polar(text,text,integer,integer,uuid) to authenticated;

-- Only a verified server-side webhook may invoke this function using service_role.
create function public.eh_finish_polar(p_id uuid,p_amount bigint,p_success boolean,p_transaction text,p_checkout text)
returns jsonb language plpgsql security definer set search_path='' as $$
declare p public.eh_polar_payments%rowtype; b public.eh_bookings%rowtype;
begin
 select * into p from public.eh_polar_payments where id=p_id for update;
 if not found then return jsonb_build_object('code','01'); end if;
 if p_amount is null or p_amount<>p.amount_vnd then return jsonb_build_object('code','04'); end if;
 if p.checkout_id is null or p.checkout_id is distinct from p_checkout then return jsonb_build_object('code','99'); end if;
 if p.status='paid' or p.status='failed' or p.status='needs_review' then return jsonb_build_object('code','02'); end if;
 if p_success is null or (p_success and (p_transaction is null or length(p_transaction)=0 or length(p_transaction)>64)) then return jsonb_build_object('code','99'); end if;
 if p.status='expired' then
   if p_success then update public.eh_polar_payments set status='needs_review',polar_order_id=p_transaction,completed_at=clock_timestamp() where id=p.id; end if;
   return jsonb_build_object('code','00');
 end if;
 if not p_success then
   update public.eh_ticket_types set reserved=reserved-p.quantity where id=p.ticket_type_id;
   update public.eh_polar_payments set status='failed',completed_at=clock_timestamp() where id=p.id;
 else
   -- The quantity is already held; do not increment reserved a second time.
   insert into public.eh_bookings(buyer_id,request_id,event_id,ticket_type_id,quantity,unit_price_vnd)
    values(p.buyer_id,p.request_id,p.event_id,p.ticket_type_id,p.quantity,p.unit_price_vnd) returning * into b;
   insert into public.eh_tickets(booking_id,buyer_id,event_id,ticket_type_id)
    select b.id,p.buyer_id,p.event_id,p.ticket_type_id from generate_series(1,p.quantity);
   update public.eh_polar_payments set status='paid',booking_id=b.id,polar_order_id=p_transaction,completed_at=clock_timestamp() where id=p.id;
 end if;
 update public.eh_sync set revision=gen_random_uuid() where id;
 return jsonb_build_object('code','00');
end; $$;
revoke all on function public.eh_finish_polar(uuid,bigint,boolean,text,text) from public,anon,authenticated;
grant execute on function public.eh_finish_polar(uuid,bigint,boolean,text,text) to service_role;
-- Serialize creation of a single checkout per reservation. Service role only.
create function public.eh_claim_polar(p_id uuid) returns jsonb
language plpgsql security definer set search_path='' as $$
declare p public.eh_polar_payments%rowtype; claim uuid:=gen_random_uuid();
begin
 select * into p from public.eh_polar_payments where id=p_id for update;
 if not found or p.status<>'pending' or p.expires_at<=clock_timestamp() then return jsonb_build_object('state','closed'); end if;
 if p.checkout_url is not null then return jsonb_build_object('state','ready','url',p.checkout_url); end if;
 if p.checkout_claimed_until>clock_timestamp() then return jsonb_build_object('state','busy'); end if;
 update public.eh_polar_payments set checkout_claimed_until=clock_timestamp()+interval '60 seconds',checkout_claim_token=claim where id=p.id;
 return jsonb_build_object('state','claimed','claim',claim);
end; $$;
revoke all on function public.eh_claim_polar(uuid) from public,anon,authenticated;
grant execute on function public.eh_claim_polar(uuid) to service_role;

create function public.eh_set_polar_checkout(p_id uuid,p_claim uuid,p_checkout text,p_url text) returns boolean
language plpgsql security definer set search_path='' as $$
begin
 if p_claim is null or p_checkout is null or p_checkout !~ '^[0-9a-f-]{36}$' or p_url is null or p_url not like 'https://sandbox.polar.sh/%' then return false; end if;
 update public.eh_polar_payments set checkout_id=p_checkout,checkout_url=p_url,checkout_claimed_until=null,checkout_claim_token=null
 where id=p_id and status='pending' and checkout_id is null and checkout_claim_token=p_claim and checkout_claimed_until>clock_timestamp() and expires_at>clock_timestamp();
 return found;
end; $$;
revoke all on function public.eh_set_polar_checkout(uuid,uuid,text,text) from public,anon,authenticated;
grant execute on function public.eh_set_polar_checkout(uuid,uuid,text,text) to service_role;
commit;
