\set event random(1, 100)
\set buyer random(1, 64)
BEGIN;
SELECT set_config('request.jwt.claim.sub', '00000000-0000-0000-0000-' || lpad(:buyer::text,12,'0'), true);
SELECT public.eh_book_event('bench-'||:event,'type-'||:event,1,120000,gen_random_uuid());
COMMIT;
