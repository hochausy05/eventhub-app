begin;
-- Releases expired sandbox inventory even when no client is active.
create extension if not exists pg_cron;
select cron.schedule('eventhub-vnpay-expire','* * * * *','select eventhub_private.expire_vnpay();');
commit;
