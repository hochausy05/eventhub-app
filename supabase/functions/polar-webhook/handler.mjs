// The supplied validator is Polar's official versioned SDK webhook validator.
export function makePolarWebhook({validateEvent, env, fetcher=fetch}) {
 return async (req)=>{
  if(req.method!=='POST')return new Response(null,{status:405});
  const base=env('SUPABASE_URL'),admin=env('SUPABASE_SERVICE_ROLE_KEY')??JSON.parse(env('SUPABASE_SECRET_KEYS')??'{}').default;
  if(!base||!admin)return new Response(null,{status:503});
  if(Number(req.headers.get('content-length')??0)>262144)return new Response(null,{status:413});
  const service={apikey:admin,Authorization:`Bearer ${admin}`,'Content-Type':'application/json'};
  const rpc=(name,body)=>fetcher(`${base}/rest/v1/rpc/${name}`,{method:'POST',headers:service,body:JSON.stringify(body),signal:AbortSignal.timeout(10000)});
  try {
   const raw=await req.text();if(new TextEncoder().encode(raw).length>262144)return new Response(null,{status:413});
   const configResponse=await rpc('eh_polar_get_config',{});if(!configResponse.ok)return new Response(null,{status:503});
   const config=await configResponse.json();if(!config.webhook_secret||!config.product_id)return new Response(null,{status:503});
   let event;try{event=await validateEvent(raw,Object.fromEntries(req.headers),config.webhook_secret)}catch{return new Response(null,{status:403})}
   if(event.type!=='order.paid')return new Response(null,{status:202});
   const order=event.data; const payment=order?.metadata?.eventhub_payment_id;
   if(!/^[0-9a-f-]{36}$/i.test(payment??'')||!/^[0-9a-f-]{36}$/i.test(order.id??'')||!/^[0-9a-f-]{36}$/i.test(order.checkout_id??'')||order.product_id!==config.product_id||order.currency!=='vnd'||!Number.isSafeInteger(order.subtotal_amount)||order.subtotal_amount<20000||order.discount_amount!==0||!Number.isSafeInteger(order.total_amount)||order.total_amount<order.subtotal_amount||order.status!=='paid')return new Response(null,{status:422});
   const response=await rpc('eh_finish_polar',{p_id:payment,p_amount:order.subtotal_amount,p_success:true,p_transaction:order.id,p_checkout:order.checkout_id});
   if(!response.ok)return new Response(null,{status:503});
   const result=await response.json();
   if(result.code==='00'||result.code==='02')return new Response(null,{status:202});
   // Delivery can precede persistence of the checkout ID; let Polar retry.
   return new Response(null,{status:503});
  }catch{return new Response(null,{status:503})}
 };
}
