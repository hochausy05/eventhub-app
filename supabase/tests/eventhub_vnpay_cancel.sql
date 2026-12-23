begin;
do $$ declare u uuid:=gen_random_uuid(); stranger uuid:=gen_random_uuid(); begin insert into auth.users(id) values(u),(stranger);insert into public.eh_staff(user_id,role) values(u,'organizer');perform set_config('qa.user',u::text,true);perform set_config('qa.stranger',stranger::text,true);end $$;
set local role authenticated;
do $$ declare e text:='evt_demo_'||left(replace(gen_random_uuid()::text,'-',''),24);t text:='tkt_demo_'||left(replace(gen_random_uuid()::text,'-',''),24);d jsonb;r jsonb;pid uuid; begin
 perform set_config('request.jwt.claim.sub',current_setting('qa.user'),true);
 d:=jsonb_build_object('id',e,'title','Cancel QA','summary','Summary','description','Details','category','technology','venue_name','Hall','address','Street','city','City','starts_at',now()+interval '7 days','ends_at',now()+interval '8 days','status','published','ticket_types',jsonb_build_array(jsonb_build_object('id',t,'name','Seat','price_vnd',10000,'capacity',2)));
 perform public.eh_save_event(d,true);r:=public.eh_begin_vnpay(e,t,1,10000,gen_random_uuid());pid:=(r->>'id')::uuid;
 perform set_config('qa.pid',pid::text,true);perform set_config('qa.type',t,true);perform set_config('qa.event',e,true);
 perform set_config('request.jwt.claim.sub',current_setting('qa.stranger'),true);
 begin perform public.eh_cancel_vnpay(pid);raise exception 'stranger_cancelled'; exception when raise_exception then if sqlerrm<>'not_allowed' then raise; end if;end;
 perform set_config('request.jwt.claim.sub',current_setting('qa.user'),true);
 r:=public.eh_cancel_vnpay(pid); if r->>'status'<>'expired' then raise exception 'cancel_not_recorded';end if;
 r:=public.eh_cancel_vnpay(pid); if r->>'status'<>'expired' then raise exception 'cancel_not_idempotent';end if;
 if (select reserved from public.eh_ticket_types where id=t)<>0 then raise exception 'hold_not_released';end if;
end $$;
reset role;
do $$ declare p uuid:=current_setting('qa.pid')::uuid;e text:=current_setting('qa.event');r jsonb;begin
 r:=public.eh_finish_vnpay(p,1000000,true,'test-late-cancel');if r->>'code'<>'00' then raise exception 'late_callback_unacknowledged';end if;
 if (select status from public.eh_vnpay_payments where id=p)<>'needs_review' then raise exception 'late_callback_not_flagged';end if;
 if exists(select 1 from public.eh_tickets where event_id=e) then raise exception 'late_ticket_issued';end if;
end $$;
rollback;
select 'vnpay cancellation tests passed' as result;
