const BASE=process.env.SUPABASE_URL, KEY=process.env.SUPABASE_SERVICE_ROLE_KEY, TOKEN=process.env.MARKET_ADMIN_TOKEN;
async function get(path){
 const r=await fetch(`${BASE}/rest/v1/${path}`,{method:"GET",headers:{apikey:KEY,Authorization:`Bearer ${KEY}`,Prefer:"count=exact",...(head?{}:{"Content-Type":"application/json"})},signal:AbortSignal.timeout(15000)});
 if(!r.ok)throw new Error(`Supabase ${r.status}: ${await r.text()}`);
 const range=r.headers.get("content-range");const count=range?Number(range.split("/")[1]):null;
 return r.json();
}
async function count(path){const r=await fetch(`${BASE}/rest/v1/${path}`,{method:"HEAD",headers:{apikey:KEY,Authorization:`Bearer ${KEY}`,Prefer:"count=exact"},signal:AbortSignal.timeout(15000)});if(!r.ok)throw new Error(`Supabase ${r.status}: ${await r.text()}`);const range=r.headers.get("content-range");return range?Number(range.split("/")[1]):0;}
export default async function handler(req,res){
 if(req.method!=="GET")return res.status(405).json({error:"Method not allowed"});
 if(!TOKEN||req.headers.authorization!==`Bearer ${TOKEN}`)return res.status(401).json({error:"Unauthorized"});
 if(!BASE||!KEY)return res.status(503).json({error:"Database is not configured"});
 try{
  const [sources,products,pharmacies,observations,runs]=await Promise.all([
   get("market_sources?select=slug,display_name,base_url,access_mode,last_status,last_checked_at,last_success_at&order=display_name"),
   count("market_products?select=id"),
   count("market_pharmacies?select=id"),
   get("market_observations?select=id,availability_status,evidence_level,observed_at,price_pln,package_grams,market_products(product_name,producer,strain_name),market_pharmacies(name,city)&order=observed_at.desc&limit=100"),
   get("market_collection_runs?select=id,status,started_at,finished_at,records_seen,records_inserted,error_message,market_sources(display_name)&order=started_at.desc&limit=15")
  ]);
  return res.status(200).json({ok:true,generated_at:new Date().toISOString(),counts:{sources:sources.length,products,pharmacies,observations:observations.length},sources,observations,runs});
 }catch(e){return res.status(502).json({error:String(e.message||e)});}
}
