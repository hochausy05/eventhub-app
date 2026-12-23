// Sandbox-only setup, restricted to an authenticated EventHub administrator.
const json=(body:unknown,status=200)=>Response.json(body,{status,headers:{'Cache-Control':'no-store'}});
Deno.serve(async(req:Request)=>{
 if(req.method!=='POST')return json({error:'method_not_allowed'},405);
 const auth=req.headers.get('authorization')??'';
 const base=Deno.env.get('SUPABASE_URL'),anon=Deno.env.get('SUPABASE_ANON_KEY')??JSON.parse(Deno.env.get('SUPABASE_PUBLISHABLE_KEYS')??'{}').default;
 const admin=Deno.env.get('SUPABASE_SERVICE_ROLE_KEY')??JSON.parse(Deno.env.get('SUPABASE_SECRET_KEYS')??'{}').default;
 const token=Deno.env.get('POLAR_ACCESS_TOKEN');
 if(!auth.startsWith('Bearer '))return json({error:'unauthorized'},401);
 if(!base||!anon||!admin||!token)return json({error:'not_configured'},503);
 try{
  const h={apikey:anon,Authorization:auth};
  const userResponse=await fetch(`${base}/auth/v1/user`,{headers:h,signal:AbortSignal.timeout(10000)});
  if(!userResponse.ok)return json({error:'unauthorized'},401);
  const user=await userResponse.json();
  if(!/^[0-9a-f-]{36}$/i.test(user.id??''))return json({error:'unauthorized'},401);
  const roles=await fetch(`${base}/rest/v1/eh_staff?select=role&user_id=eq.${user.id}`,{headers:h,signal:AbortSignal.timeout(10000)});
  if(!roles.ok||!(await roles.json()).some((row:{role:string})=>row.role==='admin'))return json({error:'forbidden'},403);
  const service={apikey:admin,Authorization:`Bearer ${admin}`,'Content-Type':'application/json'};
  const rpc=async(name:string,body:object)=>fetch(`${base}/rest/v1/rpc/${name}`,{method:'POST',headers:service,body:JSON.stringify(body),signal:AbortSignal.timeout(10000)});
  const configResponse=await rpc('eh_polar_get_config',{});
  if(!configResponse.ok)return json({error:'config_unavailable'},503);
  const config=await configResponse.json();
  const polarHeaders={Authorization:`Bearer ${token}`,'Content-Type':'application/json','Polar-Version':'2026-10'};
  const polar=async(path:string,data:object)=>fetch(`https://sandbox-api.polar.sh/v1/${path}`,{method:'POST',headers:polarHeaders,body:JSON.stringify(data),signal:AbortSignal.timeout(20000)});
  let product=config.product_id,webhook=config.webhook_id;
  if(!product){
   const orgs=await fetch('https://sandbox-api.polar.sh/v1/organizations/?limit=10',{headers:polarHeaders,signal:AbortSignal.timeout(20000)});
   if(!orgs.ok)return json({error:'organization_lookup_failed',provider_status:orgs.status},502);
   const orgData=await orgs.json();const organizations=orgData.items??[];
   if(organizations.length!==1)return json({error:'organization_ambiguous'},409);
   const currency=organizations[0].default_presentment_currency;
   if(typeof currency!=='string'||!/^[a-z]{3}$/.test(currency))return json({error:'organization_currency_invalid'},502);
   const currencies=Array.from(new Set([currency,'vnd']));
   const res=await polar('products/',{name:'EventHub Sandbox Ticket',description:'Sandbox event booking test',visibility:'private',prices:currencies.map(c=>({amount_type:'fixed',price_amount:c==='vnd'?20000:10000,price_currency:c}))});
   if(!res.ok){const e=await res.json().catch(()=>({})); const fields=Array.isArray(e.detail)?e.detail.map((d:{loc?:unknown;msg?:unknown})=>({loc:d.loc,message:d.msg})):[]; return json({error:'product_setup_failed',provider_status:res.status,fields},502);}
   const data=await res.json();product=data.id;
   if(!/^[0-9a-f-]{36}$/i.test(product??''))return json({error:'product_setup_invalid'},502);
   const saved=await rpc('eh_polar_store_config',{p_product:product});
   if(!saved.ok)return json({error:'product_save_failed'},503);
  }
  if(!webhook){
   const res=await polar('webhooks/endpoints',{url:`${base}/functions/v1/polar-webhook`,format:'raw',api_version:'2026-10',events:['order.paid']});
   if(!res.ok)return json({error:'webhook_setup_failed',provider_status:res.status,product_created:!!product},502);
   const data=await res.json();webhook=data.id;
   if(!/^[0-9a-f-]{36}$/i.test(webhook??'')||typeof data.secret!=='string'||data.secret.length<16)return json({error:'webhook_setup_invalid'},502);
   const saved=await rpc('eh_polar_store_config',{p_webhook:webhook,p_secret:data.secret});
   if(!saved.ok)return json({error:'webhook_save_failed',webhook_created:true},503);
  }
  return json({product_configured:true,webhook_configured:true,product_id:product,webhook_id:webhook});
 }catch{return json({error:'setup_unavailable'},503)}
});
