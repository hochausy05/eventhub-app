begin;
do $$ declare u uuid:=gen_random_uuid(); other uuid:=gen_random_uuid(); begin
 insert into auth.users(id) values(u),(other);
 insert into public.eh_staff(user_id,role) values(u,'organizer');
 perform set_config('qa.user',u::text,true); perform set_config('qa.other',other::text,true);
end $$;
set local role authenticated;
do $$ declare e text:='evt_demo_'||left(replace(gen_random_uuid()::text,'-',''),24); t text:='tkt_demo_'||left(replace(gen_random_uuid()::text,'-',''),24); d jsonb; r jsonb; pid uuid;
begin
 perform set_config('request.jwt.claim.sub',current_setting('qa.user'),true);
 d:=jsonb_build_object('id',e,'title','QA POLAR','summary','Summary','description','Details','category','technology','venue_name','Hall','address','Street','city','City','starts_at',now()+interval '7 days','ends_at',now()+interval '8 days','status','published','ticket_types',jsonb_build_array(jsonb_build_object('id',t,'name','Seat','price_vnd',20000,'capacity',2)));
 perform public.eh_save_event(d,true);
 r:=public.eh_begin_polar(e,t,2,20000,gen_random_uuid()); pid:=(r->>'id')::uuid;
 if (select reserved from public.eh_ticket_types where id=t)<>2 then raise exception 'hold_missing'; end if;
 if (select count(*) from public.eh_tickets where event_id=e)<>0 then raise exception 'tickets_before_payment'; end if;
 begin perform public.eh_begin_polar(e,t,1,20000,gen_random_uuid()); raise exception 'oversell'; exception when raise_exception then if sqlerrm<>'sold_out' then raise; end if; end;
 begin perform public.eh_finish_polar(pid,40000,true,'123','11111111-1111-4111-8111-111111111111'); raise exception 'permission_missing'; exception when insufficient_privilege then null; end;
 perform set_config('qa.intent',pid::text,true);perform set_config('qa.event',e,true);perform set_config('qa.type',t,true);
 perform set_config('request.jwt.claim.sub',current_setting('qa.other'),true);
 if exists(select 1 from public.eh_polar_payments where id=pid) then raise exception 'rls_broken'; end if;
end $$;
reset role;
do $$ declare pid uuid:=current_setting('qa.intent')::uuid; e text:=current_setting('qa.event'); t text:=current_setting('qa.type'); r jsonb; claim uuid; checkout text:='11111111-1111-4111-8111-111111111111'; begin
 r:=public.eh_claim_polar(pid); if r->>'state'<>'claimed' then raise exception 'claim_failed'; end if; claim:=(r->>'claim')::uuid;
 r:=public.eh_claim_polar(pid); if r->>'state'<>'busy' then raise exception 'duplicate_claim'; end if;
 if public.eh_set_polar_checkout(pid,gen_random_uuid(),checkout,'https://sandbox.polar.sh/checkout/test') then raise exception 'invalid_claim'; end if;
 if not public.eh_set_polar_checkout(pid,claim,checkout,'https://sandbox.polar.sh/checkout/test') then raise exception 'set_checkout'; end if;
 r:=public.eh_finish_polar(pid,1,true,'tx1',checkout); if r->>'code'<>'04' then raise exception 'amount_check_failed'; end if;
 r:=public.eh_finish_polar(pid,40000,true,'tx1','22222222-2222-4222-8222-222222222222'); if r->>'code'<>'99' then raise exception 'checkout_check_failed'; end if;
 r:=public.eh_finish_polar(pid,40000,true,'tx1',checkout); if r->>'code'<>'00' then raise exception 'finish_failed'; end if;
 r:=public.eh_finish_polar(pid,40000,true,'tx1',checkout); if r->>'code'<>'02' then raise exception 'duplicate_failed'; end if;
 if (select count(*) from public.eh_tickets where event_id=e)<>2 then raise exception 'ticket_count'; end if;
 if (select reserved from public.eh_ticket_types where id=t)<>2 then raise exception 'double_reservation'; end if;
end $$;
rollback;
select 'polar transaction tests passed' as result;
