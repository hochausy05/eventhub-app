begin;
-- Only the owner can cancel an unpaid sandbox hold. A later successful IPN
-- follows the existing expired -> needs_review path and never issues a ticket.
create function public.eh_cancel_vnpay(p_id uuid)
returns jsonb language plpgsql security definer set search_path='' as $$
declare actor uuid:=auth.uid(); p public.eh_vnpay_payments%rowtype;
begin
 if actor is null then raise exception 'not_allowed'; end if;
 select * into p from public.eh_vnpay_payments where id=p_id and buyer_id=actor for update;
 if not found then raise exception 'not_allowed'; end if;
 if p.status='pending' then
   update public.eh_ticket_types set reserved=reserved-p.quantity where id=p.ticket_type_id;
   update public.eh_vnpay_payments set status='expired',completed_at=clock_timestamp() where id=p.id;
   update public.eh_sync set revision=gen_random_uuid() where id;
   p.status:='expired';
 end if;
 return jsonb_build_object('status',p.status,'booking_id',p.booking_id);
end; $$;
revoke all on function public.eh_cancel_vnpay(uuid) from public,anon;
grant execute on function public.eh_cancel_vnpay(uuid) to authenticated;
commit;
