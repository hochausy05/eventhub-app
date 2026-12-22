begin;
do $$ declare u uuid:=gen_random_uuid(); begin insert into auth.users(id) values(u); perform set_config('qa.ai_user',u::text,true); end $$;
set local role authenticated;
do $$ declare i int; begin
 perform set_config('request.jwt.claim.sub',current_setting('qa.ai_user'),true);
 if has_table_privilege('authenticated','public.eh_ai_usage','select') or has_function_privilege('anon','public.eh_consume_ai_quota()','execute') then raise exception 'quota privileges wrong'; end if;
 for i in 1..5 loop perform public.eh_consume_ai_quota(); end loop;
 begin perform public.eh_consume_ai_quota(); raise exception 'limit_missing';
 exception when raise_exception then if sqlerrm <> 'ai_rate_limited' then raise; end if; end;
end $$;
rollback;
select 'AI quota tests passed' as result;
