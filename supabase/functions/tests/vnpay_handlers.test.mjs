import test from 'node:test';
import assert from 'node:assert/strict';
import {sign,canonical} from '../_shared/vnpay.mjs';

const values={SUPABASE_URL:'https://test.supabase.co',SUPABASE_ANON_KEY:'test-anon',SUPABASE_SERVICE_ROLE_KEY:'test-service',VNPAY_TMN_CODE:'TEST1234',VNPAY_HASH_SECRET:'test-secret'};
let handler;
globalThis.Deno={env:{get:(name)=>values[name]},serve:(fn)=>{handler=fn}};
await import('../vnpay-create/index.ts');
const createHandler=handler;
await import('../vnpay-ipn/index.ts');
const ipnHandler=handler;
await import('../vnpay-return/index.ts');
const returnHandler=handler;
const validBody={eventId:'event',ticketTypeId:'type',quantity:2,unitPriceVnd:10000,requestId:'d9428888-122b-4c27-b606-e2b1dd2de37d'};
const intentId='11223344-5566-4788-99aa-bbccddeeff00';
test('create signs only a server-derived amount and fixed sandbox endpoint',async()=>{
 const old=globalThis.fetch;let sent;
 globalThis.fetch=async(url,options)=>{
  if(url.endsWith('/auth/v1/user'))return Response.json({id:'user'});
  sent=JSON.parse(options.body);
  return Response.json({id:intentId,status:'pending',amount_vnd:20000,expires_at:new Date(Date.now()+15*60000).toISOString()});
 };
 try{
  const res=await createHandler(new Request('https://edge.local',{method:'POST',headers:{Authorization:'Bearer fake','Content-Type':'application/json'},body:JSON.stringify({...validBody,amount:1})}));
  assert.equal(res.status,200);const data=await res.json();const url=new URL(data.paymentUrl);
  assert.equal(url.host,'sandbox.vnpayment.vn');assert.equal(url.searchParams.get('vnp_Amount'),'2000000');
  assert.equal(url.searchParams.get('vnp_TxnRef'),intentId.replaceAll('-',''));
  assert.equal(sent.p_price,10000);assert.equal(sent.p_quantity,2);assert.equal(sent.p_amount,undefined);
 }finally{globalThis.fetch=old}
});
test('unauthorized and malformed create requests do not reach database',async()=>{
 let called=false;const old=globalThis.fetch;globalThis.fetch=async()=>{called=true;throw Error()};
 try{assert.equal((await createHandler(new Request('https://edge.local',{method:'POST',body:'{}'}))).status,401);
 assert.equal((await createHandler(new Request('https://edge.local',{method:'POST',headers:{Authorization:'Bearer fake'},body:JSON.stringify({...validBody,quantity:0})}))).status,400);
 assert.equal(called,false)}finally{globalThis.fetch=old}
});
test('IPN validates signature and fields before calling completion RPC',async()=>{
 const old=globalThis.fetch;let calls=0;let received;
 globalThis.fetch=async(_url,options)=>{calls++;received=JSON.parse(options.body);return Response.json({code:'00'})};
 try{
  const p={vnp_TmnCode:'TEST1234',vnp_TxnRef:intentId.replaceAll('-',''),vnp_Amount:'2000000',vnp_ResponseCode:'00',vnp_TransactionStatus:'00',vnp_TransactionNo:'12345'};
  const sig=await sign(values.VNPAY_HASH_SECRET,p); const query=canonical(p)+'&vnp_SecureHash='+sig;
  assert.equal((await (await ipnHandler(new Request('https://edge.local/?'+query))).json()).RspCode,'00');
  assert.equal(calls,1);assert.equal(received.p_id,intentId);assert.equal(received.p_amount,2000000);assert.equal(received.p_success,true);
  assert.equal((await (await ipnHandler(new Request('https://edge.local/?'+query.replace('2000000','1000000')))).json()).RspCode,'97');
  assert.equal((await (await ipnHandler(new Request('https://edge.local/?'+query+'&vnp_TxnRef=duplicate'))).json()).RspCode,'99');
  const missing={...p};delete missing.vnp_TransactionStatus;
  assert.equal((await (await ipnHandler(new Request('https://edge.local/?'+canonical(missing)+'&vnp_SecureHash='+await sign(values.VNPAY_HASH_SECRET,missing)))).json()).RspCode,'99');
  assert.equal(calls,1);
 }finally{globalThis.fetch=old}
});

test('return redirects without exposing or trusting payment parameters',async()=>{
 const response=await returnHandler(new Request('https://edge.local/?vnp_ResponseCode=00&vnp_SecureHash=private'));
 assert.equal(response.status,302);
 assert.equal(response.headers.get('location'),'https://eventhub-vnpay-return.hbts2308.workers.dev/');
 assert.equal(response.headers.get('cache-control'),'no-store');
 assert.equal(response.headers.get('referrer-policy'),'no-referrer');
});
test('return page offers safe navigation without claiming payment success',async()=>{
 const {default: worker}=await import('../../../cloudflare/vnpay-return/worker.mjs');
 const response=worker.fetch();
 const page=await response.text();
 assert.equal(response.headers.get('content-type'),'text/html; charset=utf-8');
 assert.match(page,/Quay lại EventHub/);
 assert.match(page,/eventhub:\/\/payment-return\/tickets/);
 assert.doesNotMatch(page,/thanh toán thành công/i);
});
