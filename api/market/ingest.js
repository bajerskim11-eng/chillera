const BASE=process.env.SUPABASE_URL,KEY=process.env.SUPABASE_SERVICE_ROLE_KEY;
async function rest(path,method="GET",body,prefer="return=representation"){
 const r=await fetch(`${BASE}/rest/v1/${path}`,{method,headers:{apikey:KEY,Authorization:`Bearer ${KEY}`,"Content-Type":"application/json",Prefer:prefer},body:body===undefined?undefined:JSON.stringify(body),signal:AbortSignal.timeout(20000)});
 if(!r.ok)throw new Error(`Supabase ${r.status}: ${await r.text()}`);return r.status===204?[]:r.json();
}
const slug=s=>String(s||"").normalize("NFD").replace(/[\u0300-\u036f]/g,"").toLowerCase().replace(/[^a-z0-9]+/g,"-").replace(/^-|-$/g,"");
export default async function handler(req,res){
 if(req.method!=="POST")return res.status(405).json({error:"Method not allowed"});
 if(!BASE||!KEY)return res.status(503).json({error:"Database is not configured"});
 let payload=req.body;if(typeof payload==="string"){try{payload=JSON.parse(payload)}catch{return res.status(400).json({error:"Invalid JSON"})}}
 const sourceSlug=payload?.source_slug,records=payload?.records;
 if(!sourceSlug||!Array.isArray(records)||records.length<1||records.length>1000)return res.status(400).json({error:"Expected { source_slug, records: [] } with 1–1000 records"});
 let tokens={};try{tokens=JSON.parse(process.env.MARKET_PARTNER_TOKENS||"{}")}catch{return res.status(500).json({error:"MARKET_PARTNER_TOKENS must be valid JSON"})}
 const expected=tokens[sourceSlug];if(!expected||req.headers.authorization!==`Bearer ${expected}`)return res.status(401).json({error:"Unauthorized partner feed"});
 try{
  const source=(await rest(`market_sources?slug=eq.${encodeURIComponent(sourceSlug)}&select=*`))[0];
  if(!source||!source.enabled) return res.status(403).json({error:"Unknown or disabled source"});
  const run=(await rest("market_collection_runs","POST",{source_id:source.id,status:"running",metadata:{ingest:"partner_feed",batch_size:records.length}}))[0];
  let written=0,skipped=0;
  try{
   for(const item of records){
    const p=item.product||{},ph=item.pharmacy||{},av=item.availability||{};
    if(!p.name||!ph.name||!ph.city||!ph.external_id||!["in_stock","out_of_stock","on_order","unknown","not_listed"].includes(av.status)){skipped++;continue}
    const productKey=p.product_key||[slug(p.producer||"unknown"),slug(p.name),p.thc_percent??"na",p.package_grams??"na"].join("|");
    const products=await rest("market_products?on_conflict=product_key","POST",{product_key:productKey,product_name:p.name,strain_name:p.strain_name||p.name,producer:p.producer||null,registry_name:p.registry_name||null,thc_percent:p.thc_percent??null,cbd_label:p.cbd_label||null,package_grams:p.package_grams??null,source_id:source.id,source_product_url:p.url||null,verification_status:"third_party_catalog_unverified"},"resolution=merge-duplicates,return=representation");
    const product=products[0];if(!product){skipped++;continue}
    const pharmacies=await rest("market_pharmacies?on_conflict=source_id,external_id","POST",{source_id:source.id,external_id:String(ph.external_id),name:ph.name,address:ph.address||null,postal_code:ph.postal_code||null,city:ph.city,voivodeship:ph.voivodeship||null,latitude:ph.latitude??null,longitude:ph.longitude??null,website_url:ph.website_url||null,phone:ph.phone||null,verification_status:"unverified"},"resolution=merge-duplicates,return=representation");
    const pharmacy=pharmacies[0];if(!pharmacy){skipped++;continue}
    await rest("market_observations","POST",{source_id:source.id,pharmacy_id:pharmacy.id,product_id:product.id,availability_status:av.status,quantity_packages:Number.isInteger(av.quantity_packages)?av.quantity_packages:null,price_pln:av.price_pln??null,package_grams:p.package_grams??null,evidence_level:"partner_feed",source_record_url:av.source_url||p.url||source.base_url,observed_at:av.observed_at||new Date().toISOString(),valid_until:av.valid_until||null,raw_record:{external_record_id:item.external_record_id||null,feed_schema:"chillera-market-v1"}});written++;
   }
   const now=new Date().toISOString();await rest(`market_collection_runs?id=eq.${run.id}`,"PATCH",{status:skipped?"partial":"success",records_seen:records.length,records_inserted:written,finished_at:now});
   await rest(`market_sources?id=eq.${source.id}`,"PATCH",{last_checked_at:now,last_success_at:now,last_status:skipped?"partial":"ok"});
   return res.status(200).json({ok:true,source:sourceSlug,received:records.length,observations_written:written,skipped,checked_at:now});
  }catch(e){await rest(`market_collection_runs?id=eq.${run.id}`,"PATCH",{status:"error",error_message:String(e.message||e).slice(0,1000),finished_at:new Date().toISOString()});throw e}
 }catch(e){return res.status(502).json({error:String(e.message||e).slice(0,1000)})}
}
