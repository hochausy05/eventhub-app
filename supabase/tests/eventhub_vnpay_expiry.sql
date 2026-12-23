begin;
do $$ declare u uuid:=gen_random_uuid(); begin insert into auth.users(id) values(u); insert into public.eh_staff(user_id,role) values(u,'organizer'); perform set_config('qa.user',u::text,true); end $$;
set local role authenticated;
do $$ declare e text:='evt_demo_'||left(replace(gen_random_uuid()::text,'-',''),24); t text:='tkt_demo_'||left(replace(gen_random_uuid()::text,'-',''),24); d jsonb; r jsonb; request uuid:=gen_random_uuid(); begin
 perform set_config('request.jwt.claim.sub',current_setting('qa.user'),true);
 d:=jsonb_build_object('id',e,'title','QA VNPAY','summary','Summary','description','Details','category','technology','venue_name','Hall','address','Street','city','City','starts_at',now()+interval '7 days','ends_at',now()+interval '8 days','status','published','ticket_types',jsonb_build_array(jsonb_build_object('id',t,'name','Seat','price_vnd',10000,'capacity',4)));
 perform public.eh_save_event(d,true);
 begin perform public.eh_begin_vnpay(e,t,1,5000,gen_random_uuid()); raise exception 'incorrect_price_accepted'; exception when raise_exception then if sqlerrm<>'ticket_changed' then raise; end if; end;
 r:=public.eh_begin_vnpay(e,t,1,10000,request);
 if r->>'id' <> public.eh_begin_vnpay(e,t,1,10000,request)->>'id' then raise exception 'request_not_idempotent'; end if;
 perform set_config('qa.failed',r->>'id',true);
 r:=public.eh_begin_vnpay(e,t,2,10000,gen_random_uuid());
 perform set_config('qa.expired',r->>'id',true);perform set_config('qa.event',e,true);perform set_config('qa.type',t,true);
end $$;
reset role;
do $$ declare f uuid:=current_setting('qa.failed')::uuid; p uuid:=current_setting('qa.expired')::uuid; e text:=current_setting('qa.event'); t text:=current_setting('qa.type'); r jsonb; begin
 r:=public.eh_finish_vnpay(f,1000000,false,'failure1'); if r->>'code'<>'00' then raise exception 'failure_not_acknowledged'; end if;
 if (select reserved from public.eh_ticket_types where id=t)<>2 then raise exception 'failure_not_released'; end if;
 update public.eh_vnpay_payments set expires_at=clock_timestamp()-interval '1 minute' where id=p;
 perform eventhub_private.expire_vnpay();
 if (select reserved from public.eh_ticket_types where id=t)<>0 then raise exception 'expired_not_released'; end if;
 r:=public.eh_finish_vnpay(p,2000000,true,'late_success1'); if r->>'code'<>'00' then raise exception 'late_not_acknowledged'; end if;
 if (select status from public.eh_vnpay_payments where id=p)<>'needs_review' then raise exception 'late_not_flagged'; end if;
 if (select count(*) from public.eh_tickets where event_id=e)<>0 then raise exception 'late_tickets_issued'; end if;
end $$;
rollback;
select 'vnpay failure and expiry tests passed' as result;
