begin;
-- Polar Sandbox identifiers are server-only. The webhook secret is encrypted in Vault.
create table eventhub_private.polar_sandbox_config (
 singleton boolean primary key default true check(singleton),
 product_id uuid,
 webhook_id uuid,
 webhook_secret_id uuid
);
revoke all on eventhub_private.polar_sandbox_config from public,anon,authenticated;
insert into eventhub_private.polar_sandbox_config(singleton) values(true);
create function public.eh_polar_store_config(p_product uuid default null,p_webhook uuid default null,p_secret text default null) returns boolean
language plpgsql security definer set search_path='' as $$
declare secret_id uuid;
begin
 if p_product is not null then update eventhub_private.polar_sandbox_config set product_id=p_product where singleton; end if;
 if p_webhook is not null and p_secret is not null and length(p_secret) between 16 and 512 then
   select webhook_secret_id into secret_id from eventhub_private.polar_sandbox_config where singleton for update;
   if secret_id is null then secret_id:=vault.create_secret(p_secret,'eventhub_polar_sandbox_webhook','Polar Sandbox webhook',null);
   else perform vault.update_secret(secret_id,p_secret,'eventhub_polar_sandbox_webhook','Polar Sandbox webhook',null); end if;
   update eventhub_private.polar_sandbox_config set webhook_id=p_webhook,webhook_secret_id=secret_id where singleton;
 end if;
 return true;
end; $$;
revoke all on function public.eh_polar_store_config(uuid,uuid,text) from public,anon,authenticated;
grant execute on function public.eh_polar_store_config(uuid,uuid,text) to service_role;
create function public.eh_polar_get_config() returns jsonb
language sql security definer set search_path='' as $$
 select jsonb_build_object('product_id',c.product_id,'webhook_id',c.webhook_id,'webhook_secret',v.decrypted_secret)
 from eventhub_private.polar_sandbox_config c left join vault.decrypted_secrets v on v.id=c.webhook_secret_id where c.singleton
$$;
revoke all on function public.eh_polar_get_config() from public,anon,authenticated;
grant execute on function public.eh_polar_get_config() to service_role;
commit;
