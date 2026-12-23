import test from 'node:test';
import assert from 'node:assert/strict';
const values={SUPABASE_URL:'https://test.supabase.co',SUPABASE_ANON_KEY:'anon',SUPABASE_SERVICE_ROLE_KEY:'service',POLAR_ACCESS_TOKEN:'secret-token'};
let handler;globalThis.Deno={env:{get:(n)=>values[n]},serve:(fn)=>{handler=fn}};
await import('../polar-provision/index.ts');
test('only authenticated administrators can provision sandbox',async()=>{
 let called=false;const old=fetch;globalThis.fetch=async()=>{called=true;return Response.json({})};
 try{assert.equal((await handler(new Request('https://test',{method:'POST'}))).status,401);assert.equal(called,false)}finally{globalThis.fetch=old}
});
test('creates product and webhook, stores secret server-side and never returns it',async()=>{
 const old=fetch;let saved=[];let calls=[];
 globalThis.fetch=async(url,opts={})=>{calls.push(String(url));
  if(url.endsWith('/auth/v1/user'))return Response.json({id:'11111111-1111-4111-8111-111111111111'});
  if(url.includes('/eh_staff?'))return Response.json([{role:'admin'}]);
  if(url.endsWith('/eh_polar_get_config'))return Response.json({product_id:null,webhook_id:null});
  if(url.endsWith('/eh_polar_store_config')){saved.push(JSON.parse(opts.body));return Response.json(true)}
  if(url.includes('/v1/organizations/'))return Response.json({items:[{default_presentment_currency:'vnd'}]});
  if(url.endsWith('/v1/products/'))return Response.json({id:'22222222-2222-4222-8222-222222222222'});
  if(url.endsWith('/v1/webhooks/endpoints'))return Response.json({id:'33333333-3333-4333-8333-333333333333',secret:'whsec_FAKESANDBOXSECRET0123456789'});
  throw Error('unexpected');};
 try{const res=await handler(new Request('https://test',{method:'POST',headers:{authorization:'Bearer test'}}));const body=await res.text();assert.equal(res.status,200);assert(!body.includes('FAKESANDBOXSECRET'));assert.equal(saved.length,2);assert.equal(saved[1].p_secret,'whsec_FAKESANDBOXSECRET0123456789');assert(calls.some(u=>u.startsWith('https://sandbox-api.polar.sh/')))}finally{globalThis.fetch=old}
});
