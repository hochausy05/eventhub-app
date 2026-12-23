import {canonical,sign,vnTime} from '../_shared/vnpay.mjs';
const cors={'Access-Control-Allow-Origin':'*','Access-Control-Allow-Headers':'authorization, apikey, content-type, x-client-info','Access-Control-Allow-Methods':'POST, OPTIONS'};
const reply=(body:unknown,status=200)=>new Response(JSON.stringify(body),{status,headers:{...cors,'Content-Type':'application/json','Cache-Control':'no-store'}});
Deno.serve(async(req:Request)=>{
 if(req.method==='OPTIONS')return new Response('ok',{headers:cors});
 if(req.method!=='POST')return reply({error:'method_not_allowed'},405);
 const authorization=req.headers.get('authorization')??'';
 if(!authorization.startsWith('Bearer '))return reply({error:'unauthorized'},401);
 const url=Deno.env.get('SUPABASE_URL');
 const anon=Deno.env.get('SUPABASE_ANON_KEY')??JSON.parse(Deno.env.get('SUPABASE_PUBLISHABLE_KEYS')??'{}').default;
 const merchant=Deno.env.get('VNPAY_TMN_CODE'), secret=Deno.env.get('VNPAY_HASH_SECRET');
 if(!url||!anon||!merchant||!secret)return reply({error:'service_not_configured'},503);
 let input;
 try{input=await req.json()}catch{return reply({error:'invalid_input'},400)}
 if(typeof input?.eventId!=='string'||input.eventId.length>128||typeof input?.ticketTypeId!=='string'||input.ticketTypeId.length>128||!Number.isInteger(input?.quantity)||input.quantity<1||input.quantity>4||!Number.isInteger(input?.unitPriceVnd)||input.unitPriceVnd<0||typeof input?.requestId!=='string'||!/^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i.test(input.requestId))return reply({error:'invalid_input'},400);
 const headers={apikey:anon,Authorization:authorization,'Content-Type':'application/json'};
 try{
  const user=await fetch(`${url}/auth/v1/user`,{headers,signal:AbortSignal.timeout(10000)});
  if(!user.ok)return reply({error:'unauthorized'},401);
  const response=await fetch(`${url}/rest/v1/rpc/eh_begin_vnpay`,{method:'POST',headers,body:JSON.stringify({p_event:input.eventId,p_type:input.ticketTypeId,p_quantity:input.quantity,p_price:input.unitPriceVnd,p_request:input.requestId}),signal:AbortSignal.timeout(10000)});
  if(!response.ok){const detail=await response.json().catch(()=>({}));const known=['sold_out','ticket_changed','vnpay_minimum','event_closed','too_many_pending','invalid_booking','request_mismatch'];return reply({error:known.includes(detail.message)?detail.message:'booking_unavailable'},409)}
  const payment=await response.json();
  if(!/^[0-9a-f-]{36}$/i.test(payment.id??'')||!Number.isSafeInteger(payment.amount_vnd)||payment.amount_vnd<5000||!Number.isFinite(Date.parse(payment.expires_at)))return reply({error:'service_unavailable'},503);
  if(payment.status!=='pending')return reply({error:'payment_not_pending',status:payment.status},409);
  const created=new Date(), expires=new Date(payment.expires_at);
  if(expires.getTime()<=created.getTime())return reply({error:'payment_expired'},409);
  const ip=(req.headers.get('cf-connecting-ip')??req.headers.get('x-forwarded-for')?.split(',')[0]??'127.0.0.1').trim();
  const params={vnp_Version:'2.1.0',vnp_Command:'pay',vnp_TmnCode:merchant,vnp_Amount:String(payment.amount_vnd*100),vnp_CurrCode:'VND',vnp_TxnRef:payment.id.replaceAll('-',''),vnp_OrderInfo:`EventHub ${payment.id.replaceAll('-','')}`,vnp_OrderType:'other',vnp_Locale:'vn',vnp_ReturnUrl:`${url}/functions/v1/vnpay-return`,vnp_IpAddr:ip,vnp_CreateDate:vnTime(created),vnp_ExpireDate:vnTime(expires)};
  const hash=await sign(secret,params);
  return reply({id:payment.id,expiresAt:payment.expires_at,paymentUrl:`https://sandbox.vnpayment.vn/paymentv2/vpcpay.html?${canonical(params)}&vnp_SecureHash=${hash}`});
 }catch{return reply({error:'service_unavailable'},503)}
});
