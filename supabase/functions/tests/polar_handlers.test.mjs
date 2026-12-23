import test from 'node:test';import assert from 'node:assert/strict';
let handler;const envs={SUPABASE_URL:'https://test.supabase.co',SUPABASE_ANON_KEY:'anon',SUPABASE_SERVICE_ROLE_KEY:'service',POLAR_ACCESS_TOKEN:'test-token'};
globalThis.Deno={env:{get:n=>envs[n]},serve:fn=>handler=fn};await import('../polar-create/index.ts');const create=handler;
import {makePolarWebhook} from '../polar-webhook/handler.mjs';
const pid='11111111-1111-4111-8111-111111111111',product='22222222-2222-4222-8222-222222222222',checkout='33333333-3333-4333-8333-333333333333',claim='44444444-4444-4444-8444-444444444444';
test('checkout uses reserved price, correct currency and sandbox',async()=>{
 const old=fetch;let sent;
 globalThis.fetch=async(url,opts={})=>{
  if(url.endsWith('/auth/v1/user'))return Response.json({id:pid});
  if(url.endsWith('/eh_polar_get_config'))return Response.json({product_id:product,webhook_id:checkout,webhook_secret:'fake'});
  if(url.endsWith('/eh_begin_polar'))return Response.json({id:pid,status:'pending',amount_vnd:40000,expires_at:new Date(Date.now()+600000).toISOString()});
  if(url.endsWith('/eh_claim_polar'))return Response.json({state:'claimed',claim});
  if(url.endsWith('/eh_set_polar_checkout'))return Response.json(true);
  if(url==='https://sandbox-api.polar.sh/v1/checkouts/'){sent=JSON.parse(opts.body);return Response.json({id:checkout,url:'https://sandbox.polar.sh/checkout/test'})}
  throw Error('unexpected');};
 try{const r=await create(new Request('https://edge.test',{method:'POST',headers:{authorization:'Bearer test'},body:JSON.stringify({eventId:'event',ticketTypeId:'type',quantity:2,unitPriceVnd:20000,requestId:claim,amount:1})}));assert.equal(r.status,200);assert.equal(sent.prices[product][0].price_amount,40000);assert.equal(sent.currency,'vnd');assert.equal(sent.allow_discount_codes,false);assert.equal(sent.metadata.eventhub_payment_id,pid)}finally{globalThis.fetch=old}
});
test('webhook requires verification and matching paid order before RPC',async()=>{
 let count=0;const order={id:claim,checkout_id:checkout,product_id:product,currency:'vnd',subtotal_amount:40000,total_amount:40000,discount_amount:0,status:'paid',metadata:{eventhub_payment_id:pid}};
 const env=n=>envs[n];const fetcher=async(url)=>{if(url.endsWith('/eh_polar_get_config'))return Response.json({product_id:product,webhook_secret:'fake'});count++;return Response.json({code:'00'})};
 const req=()=>new Request('https://edge.test',{method:'POST',body:'{}'});
 let fn=makePolarWebhook({env,fetcher,validateEvent:async()=>{throw Error('bad signature')}});assert.equal((await fn(req())).status,403);assert.equal(count,0);
 fn=makePolarWebhook({env,fetcher,validateEvent:async()=>({type:'order.paid',data:{...order,currency:'usd'}})});assert.equal((await fn(req())).status,422);assert.equal(count,0);
 fn=makePolarWebhook({env,fetcher,validateEvent:async()=>({type:'order.paid',data:order})});assert.equal((await fn(req())).status,202);assert.equal(count,1);
});
