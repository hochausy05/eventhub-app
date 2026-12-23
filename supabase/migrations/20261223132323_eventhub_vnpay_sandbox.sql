begin;
-- Sandbox reservations are separate from confirmed bookings and never contain secrets.
create table public.eh_vnpay_payments (
 id uuid primary key default gen_random_uuid(),
 buyer_id uuid not null references auth.users(id),
 request_id uuid not null,
 event_id text not null,
 ticket_type_id text not null,
 quantity integer not null check(quantity between 1 and 4),
 unit_price_vnd integer not null check(unit_price_vnd > 0),
 amount_vnd bigint not null check(amount_vnd >= 5000),
 status text not null default 'pending' check(status in ('pending','paid','failed','expired','needs_review')),
 booking_id uuid references public.eh_bookings(id),
 vnp_transaction_no text unique,
 created_at timestamptz not null default now(),
 expires_at timestamptz not null default (now()+interval '15 minutes'),
 completed_at timestamptz,
 unique(buyer_id,request_id),
 foreign key(event_id,ticket_type_id) references public.eh_ticket_types(event_id,id)
);
create index eh_vnpay_expiry on public.eh_vnpay_payments(expires_at) where status='pending';
alter table public.eh_vnpay_payments enable row level security;
revoke all on public.eh_vnpay_payments from public,anon,authenticated;
grant select on public.eh_vnpay_payments to authenticated;
create policy eh_vnpay_own on public.eh_vnpay_payments for select to authenticated using (buyer_id=(select auth.uid()));

-- Lock each intent first, then its ticket type; callback uses the same order.
create function eventhub_private.expire_vnpay() returns integer
language plpgsql security definer set search_path='' as $$
declare p public.eh_vnpay_payments%rowtype; n integer:=0;
begin
 for p in select * from public.eh_vnpay_payments where status='pending' and expires_at <= clock_timestamp()
   order by ticket_type_id,id for update skip locked limit 100 loop
   update public.eh_ticket_types set reserved=reserved-p.quantity where id=p.ticket_type_id;
   update public.eh_vnpay_payments set status='expired',completed_at=clock_timestamp() where id=p.id;
   n:=n+1;
 end loop;
 if n>0 then update public.eh_sync set revision=gen_random_uuid() where id; end if;
 return n;
end; $$;
revoke all on function eventhub_private.expire_vnpay() from public,anon,authenticated;

create function public.eh_begin_vnpay(p_event text,p_type text,p_quantity integer,p_price integer,p_request uuid)
returns jsonb language plpgsql security definer set search_path='' as $$
declare actor uuid:=auth.uid(); ev public.eh_events%rowtype; t public.eh_ticket_types%rowtype; p public.eh_vnpay_payments%rowtype;
begin
 if actor is null or p_request is null or p_quantity not between 1 and 4 or p_quantity is null then raise exception 'invalid_booking'; end if;
 perform pg_advisory_xact_lock(hashtextextended(actor::text||p_request::text,0));
 select * into p from public.eh_vnpay_payments where buyer_id=actor and request_id=p_request;
 if found then
   if (p.event_id,p.ticket_type_id,p.quantity,p.unit_price_vnd) is distinct from (p_event,p_type,p_quantity,p_price) then raise exception 'request_mismatch'; end if;
   return jsonb_build_object('id',p.id,'status',p.status,'amount_vnd',p.amount_vnd,'expires_at',p.expires_at);
 end if;
 perform eventhub_private.expire_vnpay();
 if (select count(*) from public.eh_vnpay_payments where buyer_id=actor and status='pending') >= 3 then raise exception 'too_many_pending'; end if;
 select * into ev from public.eh_events where id=p_event for share;
 if not found or ev.status<>'published' or ev.starts_at<=clock_timestamp() then raise exception 'event_closed'; end if;
 select * into t from public.eh_ticket_types where id=p_type and event_id=p_event for update;
 if not found or p_price is null or t.price_vnd<>p_price then raise exception 'ticket_changed'; end if;
 if t.price_vnd::bigint*p_quantity < 5000 then raise exception 'vnpay_minimum'; end if;
 if t.sold_quantity+t.reserved+p_quantity>t.capacity then raise exception 'sold_out'; end if;
 update public.eh_ticket_types set reserved=reserved+p_quantity where id=t.id;
 insert into public.eh_vnpay_payments(buyer_id,request_id,event_id,ticket_type_id,quantity,unit_price_vnd,amount_vnd)
 values(actor,p_request,p_event,p_type,p_quantity,t.price_vnd,t.price_vnd::bigint*p_quantity) returning * into p;
 update public.eh_sync set revision=gen_random_uuid() where id;
 return jsonb_build_object('id',p.id,'status',p.status,'amount_vnd',p.amount_vnd,'expires_at',p.expires_at);
end; $$;
revoke all on function public.eh_begin_vnpay(text,text,integer,integer,uuid) from public,anon;
grant execute on function public.eh_begin_vnpay(text,text,integer,integer,uuid) to authenticated;

-- Only a verified server-side IPN may invoke this function using service_role.
create function public.eh_finish_vnpay(p_id uuid,p_amount bigint,p_success boolean,p_transaction text)
returns jsonb language plpgsql security definer set search_path='' as $$
declare p public.eh_vnpay_payments%rowtype; b public.eh_bookings%rowtype;
begin
 select * into p from public.eh_vnpay_payments where id=p_id for update;
 if not found then return jsonb_build_object('code','01'); end if;
 if p_amount is null or p_amount<>p.amount_vnd*100 then return jsonb_build_object('code','04'); end if;
 if p.status='paid' or p.status='failed' or p.status='needs_review' then return jsonb_build_object('code','02'); end if;
 if p_success is null or (p_success and (p_transaction is null or length(p_transaction)=0 or length(p_transaction)>64)) then return jsonb_build_object('code','99'); end if;
 if p.status='expired' then
   if p_success then update public.eh_vnpay_payments set status='needs_review',vnp_transaction_no=p_transaction,completed_at=clock_timestamp() where id=p.id; end if;
   return jsonb_build_object('code','00');
 end if;
 if not p_success then
   update public.eh_ticket_types set reserved=reserved-p.quantity where id=p.ticket_type_id;
   update public.eh_vnpay_payments set status='failed',completed_at=clock_timestamp() where id=p.id;
 else
   -- The quantity is already held; do not increment reserved a second time.
   insert into public.eh_bookings(buyer_id,request_id,event_id,ticket_type_id,quantity,unit_price_vnd)
    values(p.buyer_id,p.request_id,p.event_id,p.ticket_type_id,p.quantity,p.unit_price_vnd) returning * into b;
   insert into public.eh_tickets(booking_id,buyer_id,event_id,ticket_type_id)
    select b.id,p.buyer_id,p.event_id,p.ticket_type_id from generate_series(1,p.quantity);
   update public.eh_vnpay_payments set status='paid',booking_id=b.id,vnp_transaction_no=p_transaction,completed_at=clock_timestamp() where id=p.id;
 end if;
 update public.eh_sync set revision=gen_random_uuid() where id;
 return jsonb_build_object('code','00');
end; $$;
revoke all on function public.eh_finish_vnpay(uuid,bigint,boolean,text) from public,anon,authenticated;
grant execute on function public.eh_finish_vnpay(uuid,bigint,boolean,text) to service_role;
commit;
