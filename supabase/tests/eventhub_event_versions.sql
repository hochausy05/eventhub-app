begin;
do $$ declare staff uuid:=gen_random_uuid(); stranger uuid:=gen_random_uuid(); begin
 insert into auth.users(id) values(staff),(stranger);
 insert into public.eh_staff(user_id,role) values(staff,'organizer');
 perform set_config('qa.staff',staff::text,true); perform set_config('qa.stranger',stranger::text,true);
end $$;
set local role authenticated;
do $$
declare ev text:='evt_demo_'||left(replace(gen_random_uuid()::text,'-',''),24);
 typ text:='tkt_demo_'||left(replace(gen_random_uuid()::text,'-',''),24);
 data jsonb; v bigint;
begin
 perform set_config('request.jwt.claim.sub',current_setting('qa.staff'),true);
 data:=jsonb_build_object('id',ev,'title','Original','summary','Summary','description','Details',
 'category','music','venue_name','Hall','address','Street','city','City',
 'starts_at',now()+interval '7 days','ends_at',now()+interval '8 days','status','draft',
 'ticket_types',jsonb_build_array(jsonb_build_object('id',typ,'name','Seat','price_vnd',0,'capacity',2)));
 perform public.eh_save_event(data,true);
 select sync_version into strict v from public.eh_events where id=ev;
 perform public.eh_save_event_checked(data||'{"title":"First update"}'::jsonb,v);
 if (select sync_version from public.eh_events where id=ev) <> v+1 then raise exception 'version_not_incremented'; end if;
 begin
  perform public.eh_save_event_checked(data||'{"title":"Stale update"}'::jsonb,v);
  raise exception 'conflict_missing';
 exception when raise_exception then if sqlerrm <> 'event_conflict' then raise; end if; end;
 if (select title from public.eh_events where id=ev) <> 'First update' then raise exception 'stale_overwrite'; end if;
 perform set_config('request.jwt.claim.sub',current_setting('qa.stranger'),true);
 begin
  perform public.eh_save_event_checked(data,v+1); raise exception 'permission_missing';
 exception when raise_exception then if sqlerrm <> 'not_allowed' then raise; end if; end;
end $$;
rollback;
select 'event version tests passed' as result;
