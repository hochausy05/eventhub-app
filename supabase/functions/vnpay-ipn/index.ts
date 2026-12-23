import {parseUnique,verify} from '../_shared/vnpay.mjs';
const reply=(code:string,message:string)=>new Response(JSON.stringify({RspCode:code,Message:message}),{headers:{'Content-Type':'application/json','Cache-Control':'no-store'}});
Deno.serve(async(req:Request)=>{
 if(req.method!=='GET')return reply('99','Invalid method');
 const url=Deno.env.get('SUPABASE_URL'), secret=Deno.env.get('VNPAY_HASH_SECRET'), merchant=Deno.env.get('VNPAY_TMN_CODE');
 const admin=Deno.env.get('SUPABASE_SERVICE_ROLE_KEY')??JSON.parse(Deno.env.get('SUPABASE_SECRET_KEYS')??'{}').default;
 if(!url||!secret||!merchant||!admin)return reply('99','Service unavailable');
 try{
  const params=parseUnique(new URL(req.url).searchParams);
  if(!await verify(secret,params))return reply('97','Invalid signature');
  if(params.vnp_TmnCode!==merchant||!/^[0-9a-f]{32}$/i.test(params.vnp_TxnRef??'')||!/^\d{1,16}$/.test(params.vnp_Amount??'')||!Number.isSafeInteger(Number(params.vnp_Amount))||!/^\d{2}$/.test(params.vnp_ResponseCode??'')||!/^\d{2}$/.test(params.vnp_TransactionStatus??''))return reply('99','Invalid data');
  const ref=params.vnp_TxnRef;
  const id=`${ref.slice(0,8)}-${ref.slice(8,12)}-${ref.slice(12,16)}-${ref.slice(16,20)}-${ref.slice(20)}`;
  const response=await fetch(`${url}/rest/v1/rpc/eh_finish_vnpay`,{method:'POST',headers:{apikey:admin,Authorization:`Bearer ${admin}`,'Content-Type':'application/json'},body:JSON.stringify({p_id:id,p_amount:Number(params.vnp_Amount),p_success:params.vnp_ResponseCode==='00'&&params.vnp_TransactionStatus==='00',p_transaction:params.vnp_TransactionNo??null}),signal:AbortSignal.timeout(10000)});
  if(!response.ok)return reply('99','Processing error');
  const data=await response.json();const messages:Record<string,string>={'00':'Confirm Success','01':'Order not Found','02':'Order already confirmed','04':'Invalid amount','99':'Invalid data'};
  return reply(data.code,messages[data.code]??'Processing error');
 }catch{return reply('99','Processing error')}
});
