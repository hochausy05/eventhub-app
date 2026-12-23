// Creates a Polar Sandbox session only for a validated and reserved EventHub order.
const cors={'Access-Control-Allow-Origin':'*','Access-Control-Allow-Headers':'authorization, apikey, content-type, x-client-info','Access-Control-Allow-Methods':'POST, OPTIONS'};
const reply=(body:unknown,status=200)=>Response.json(body,{status,headers:{...cors,'Cache-Control':'no-store'}});
Deno.serve(async(req:Request)=>{
 if(req.method==='OPTIONS')return new Response('ok',{headers:cors});
 if(req.method!=='POST')return reply({error:'method_not_allowed'},405);
 const auth=req.headers.get('authorization')??'';
 const base=Deno.env.get('SUPABASE_URL');
 const anon=Deno.env.get('SUPABASE_ANON_KEY')??JSON.parse(Deno.env.get('SUPABASE_PUBLISHABLE_KEYS')??'{}').default;
 const admin=Deno.env.get('SUPABASE_SERVICE_ROLE_KEY')??JSON.parse(Deno.env.get('SUPABASE_SECRET_KEYS')??'{}').default;
 const token=Deno.env.get('POLAR_ACCESS_TOKEN');
 if(!auth.startsWith('Bearer '))return reply({error:'unauthorized'},401);
 if(!base||!anon||!admin||!token)return reply({error:'service_not_configured'},503);
 let input;try{input=await req.json()}catch{return reply({error:'invalid_input'},400)}
 if(typeof input?.eventId!=='string'||input.eventId.length>128||typeof input?.ticketTypeId!=='string'||input.ticketTypeId.length>128||!Number.isInteger(input?.quantity)||input.quantity<1||input.quantity>4||!Number.isInteger(input?.unitPriceVnd)||input.unitPriceVnd<0||typeof input?.requestId!=='string'||!/^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i.test(input.requestId))return reply({error:'invalid_input'},400);
 const userHeaders={apikey:anon,Authorization:auth,'Content-Type':'application/json'};
 const serviceHeaders={apikey:admin,Authorization:`Bearer ${admin}`,'Content-Type':'application/json'};
 const rpc=async(name:string,body:object,headers:Record<string,string>)=>fetch(`${base}/rest/v1/rpc/${name}`,{method:'POST',headers,body:JSON.stringify(body),signal:AbortSignal.timeout(10000)});
 try{
  const userResponse=await fetch(`${base}/auth/v1/user`,{headers:userHeaders,signal:AbortSignal.timeout(10000)});
  if(!userResponse.ok)return reply({error:'unauthorized'},401);
  const user=await userResponse.json();
  const configResponse=await rpc('eh_polar_get_config',{},serviceHeaders);
  if(!configResponse.ok)return reply({error:'service_not_configured'},503);
  const config=await configResponse.json();const product=config.product_id;
  if(!/^[0-9a-f-]{36}$/i.test(product??'')||!config.webhook_id||!config.webhook_secret)return reply({error:'service_not_configured'},503);
  const begin=await rpc('eh_begin_polar',{p_event:input.eventId,p_type:input.ticketTypeId,p_quantity:input.quantity,p_price:input.unitPriceVnd,p_request:input.requestId},userHeaders);
  if(!begin.ok){const e=await begin.json().catch(()=>({}));const known=['sold_out','ticket_changed','polar_minimum','event_closed','too_many_pending','invalid_booking','request_mismatch'];return reply({error:known.includes(e.message)?e.message:'booking_unavailable'},409)}
  const payment=await begin.json();
  if(!/^[0-9a-f-]{36}$/i.test(payment.id??'')||!Number.isSafeInteger(payment.amount_vnd)||payment.amount_vnd<20000||!Number.isFinite(Date.parse(payment.expires_at)))return reply({error:'service_unavailable'},503);
  if(payment.status!=='pending'||Date.parse(payment.expires_at)<=Date.now())return reply({error:'payment_expired'},409);
  const claimResponse=await rpc('eh_claim_polar',{p_id:payment.id},serviceHeaders);
  if(!claimResponse.ok)return reply({error:'service_unavailable'},503);
  const claim=await claimResponse.json();
  if(claim.state==='ready')return reply({id:payment.id,expiresAt:payment.expires_at,paymentUrl:claim.url});
  if(claim.state!=='claimed')return reply({error:claim.state==='busy'?'checkout_busy':'payment_expired'},409);
  const create=await fetch('https://sandbox-api.polar.sh/v1/checkouts/',{method:'POST',headers:{Authorization:`Bearer ${token}`,'Content-Type':'application/json','Polar-Version':'2026-10'},body:JSON.stringify({products:[product],currency:'vnd',prices:{[product]:[{amount_type:'fixed',price_amount:payment.amount_vnd,price_currency:'vnd'}]},allow_discount_codes:false,external_customer_id:user.id,metadata:{eventhub_payment_id:payment.id},success_url:'https://eventhub-vnpay-return.hbts2308.workers.dev/polar',return_url:'https://eventhub-vnpay-return.hbts2308.workers.dev/polar'}),signal:AbortSignal.timeout(20000)});
  if(!create.ok)return reply({error:'provider_unavailable'},502);
  const checkout=await create.json();let checkoutUrl;try{checkoutUrl=new URL(checkout.url)}catch{return reply({error:'provider_response_invalid'},502)}
  if(!/^[0-9a-f-]{36}$/i.test(checkout.id??'')||checkoutUrl.protocol!=='https:'||checkoutUrl.hostname!=='sandbox.polar.sh'||checkoutUrl.username||checkoutUrl.password)return reply({error:'provider_response_invalid'},502);
  const saved=await rpc('eh_set_polar_checkout',{p_id:payment.id,p_claim:claim.claim,p_checkout:checkout.id,p_url:checkoutUrl.toString()},serviceHeaders);
  if(!saved.ok||await saved.json()!==true)return reply({error:'checkout_unavailable'},409);
  return reply({id:payment.id,expiresAt:payment.expires_at,paymentUrl:checkoutUrl.toString()});
 }catch{return reply({error:'service_unavailable'},503)}
});
