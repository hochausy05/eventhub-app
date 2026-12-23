begin; select cron.schedule('eventhub-polar-expire','* * * * *','select eventhub_private.expire_polar();'); commit;
