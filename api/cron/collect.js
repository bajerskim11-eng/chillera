const BASE=process.env.SUPABASE_URL,KEY=process.env.SUPABASE_SERVICE_ROLE_KEY,CRON_SECRET=process.env.CRON_SECRET;
const SOURCE_SLUG="mn8-konopiarz",SOURCE_URL="https://www.mn8.pl/";
const PRODUCERS=["AURORA","BLISS PHARMA","CANTOURAGE","COSMA","CANOPY GROWTH","FOUR20 PHARMA","FOUR 20 PHARMA","PHYTOPUR BIO","SUPROBION","SYNOPTIS","S-LAB","TILRAY","CANPOLAND","MEDALCHEMY","MEDEZIN","ODI PHARMA","POLFARMEX"];
async function rest(path,method="GET",body,prefer="return=representation"){
 const r=await fetch(`${BASE}/rest/v1/${path}`,{method,headers:{apikey:KEY,Authorization:`Bearer ${KEY}`,"Content-Type":"application/json",Prefer:prefer},body:body===undefined?undefined:JSON.stringify(body),signal:AbortSignal.timeout(20000)});
 if(!r.ok)throw new Error(`Supabase ${r.status}: ${await r.text()}`);return r.status===204?[]:r.json();
}
function htmlText(html){
 return html.replace(/<script[\s\S]*?<\/script>/gi," ").replace(/<style[\s\S]*?<\/style>/gi," ")
 .replace(/<br\s*\/?\s*>/gi,"\n").replace(/<\/(?:p|div|li|tr|h[1-6])\s*>/gi,"\n")
 .replace(/<(?:p|div|li|tr|h[1-6])\b[^>]*>/gi,"\n").replace(/<[^>]+>/g," ")
 .replace(/&nbsp;|&#160;/gi," ").replace(/&amp;/gi,"&").replace(/&lt;/gi,"<").replace(/&gt;/gi,">")
 .replace(/&quot;/gi,'"').replace(/&#39;|&apos;/gi,"'").replace(/\u00a0/g," ")
 .replace(/[ \t]+/g," ").replace(/\s*\n\s*/g,"\n").trim();
}
function slug(s){return s.normalize("NFD").replace(/[\u0300-\u036f]/g,"").toLowerCase().replace(/[^a-z0-9]+/g,"-").replace(/^-|-$/g,"");}
function parseMn8(html){
 const rows=[];
 for(const raw of htmlText(html).split("\n")){
  const line=raw.trim().replace(/\s+/g," ");
  if(!/\bTHC\s*[0-9]+(?:[.,][0-9]+)?\s*%/i.test(line)||!/\bZŁ\b/i.test(line))continue;
  const producer=PRODUCERS.find(p=>line.toUpperCase().startsWith(p+" "));if(!producer)continue;
  const thcMatch=line.match(/\bTHC\s*([0-9]+(?:[.,][0-9]+)?)\s*%/i);
  const cbdMatch=line.match(/\bCBD\s*([^\s,]+)/i);
  const priceMatch=line.match(/([0-9]+(?:[.,][0-9]+)?)\s*ZŁ\s*[-–]\s*([0-9]+(?:[.,][0-9]+)?)\s*G\b/i);
  if(!thcMatch||!priceMatch)continue;
  let tail=line.slice(line.toUpperCase().indexOf("THC")+3).replace(/^[^A-Z0-9]*/i,"").replace(/^[0-9]+(?:[.,][0-9]+)?\s*%\s*/,"");
  if(/^,?\s*CBD\b/i.test(tail))tail=tail.replace(/^,?\s*CBD\s*[^\s,]+\s*/i,"");
  const family=tail.match(/\b(INDICA|SATIVA|HYBRYDA)\b/i);
  const name=(family?tail.slice(0,family.index):tail.split(/\s+[0-9]+(?:[.,][0-9]+)?\s*ZŁ/i)[0]).replace(/^[\s,:;>\-]+|[\s,:;>\-]+$/g,"").trim();
  if(!name||name.length>90)continue;
  const grams=Number(priceMatch[2].replace(",",".")),price=Number(priceMatch[1].replace(",",".")),thc=Number(thcMatch[1].replace(",","."));
  rows.push({product_key:[slug(producer),slug(name),thc,grams].join("|"),product_name:name,strain_name:name,producer:producer.replace("FOUR20","FOUR 20"),thc_percent:thc,cbd_label:cbdMatch?cbdMatch[1].replace(/[;,]/g,"").trim():null,package_grams:grams,price_pln:price,family:family?.[1]?.toLowerCase()||null,raw_line:line});
 }
 return [...new Map(rows.map(r=>[r.product_key,r])).values()];
}
export default async function handler(req,res){
 if(req.method!=="GET")return res.status(405).json({error:"Method not allowed"});
 if(!CRON_SECRET||req.headers.authorization!==`Bearer ${CRON_SECRET}`)return res.status(401).json({error:"Unauthorized"});
 if(!BASE||!KEY)return res.status(503).json({error:"Missing SUPABASE_URL or SUPABASE_SERVICE_ROLE_KEY"});
 let source,run;
 try{
  source=(await rest(`market_sources?slug=eq.${SOURCE_SLUG}&select=*`))[0];if(!source)throw new Error("MN8 source record is missing");
  run=(await rest("market_collection_runs","POST",{source_id:source.id,status:"running"}))[0];
  const response=await fetch(SOURCE_URL,{headers:{"User-Agent":"ChilleraMarketMonitor/1.0 (public catalogue monitor)","Accept":"text/html"},signal:AbortSignal.timeout(25000),cache:"no-store"});
  if(!response.ok)throw new Error(`MN8 HTTP ${response.status}`);
  const html=await response.text(),records=parseMn8(html);if(!records.length)throw new Error("MN8 loaded but parser found no product rows; check the source markup before importing");
  const digest=await crypto.subtle.digest("SHA-256",new TextEncoder().encode(html)),hash=[...new Uint8Array(digest)].map(x=>x.toString(16).padStart(2,"0")).join("");
  await rest("market_source_snapshots","POST",{run_id:run.id,source_id:source.id,content_sha256:hash,content_type:response.headers.get("content-type"),body_excerpt:html.slice(0,3500),parser_version:"mn8-v2"});
  let inserted=0;
  for(const item of records){
   const rows=await rest("market_products?on_conflict=product_key","POST",{product_key:item.product_key,product_name:item.product_name,strain_name:item.strain_name,producer:item.producer,thc_percent:item.thc_percent,cbd_label:item.cbd_label,package_grams:item.package_grams,source_id:source.id,source_product_url:SOURCE_URL,verification_status:"third_party_catalog_unverified"},"resolution=merge-duplicates,return=representation");
   const product=rows[0];if(!product)continue;
   await rest("market_observations","POST",{source_id:source.id,product_id:product.id,availability_status:"unknown",price_pln:item.price_pln,package_grams:item.package_grams,evidence_level:"public_listing",source_record_url:SOURCE_URL,raw_record:{family:item.family,source_line:item.raw_line,meaning:"MN8 public price-list listing; not pharmacy stock confirmation"}});
   inserted++;
  }
  const now=new Date().toISOString();
  await rest(`market_collection_runs?id=eq.${run.id}`,"PATCH",{status:"success",http_status:response.status,records_seen:records.length,records_inserted:inserted,finished_at:now});
  await rest(`market_sources?id=eq.${source.id}`,"PATCH",{last_checked_at:now,last_success_at:now,last_status:"ok"});
  return res.status(200).json({ok:true,source:SOURCE_SLUG,records_seen:records.length,records_upserted:inserted,checked_at:now,note:"MN8 listing and prices collected. Pharmacy stock remains unknown until an authorized pharmacy-level feed confirms it."});
 }catch(error){
  const message=String(error.message||error).slice(0,1200);
  if(run?.id)try{await rest(`market_collection_runs?id=eq.${run.id}`,"PATCH",{status:"error",error_message:message,finished_at:new Date().toISOString()});}catch{}
  if(source?.id)try{await rest(`market_sources?id=eq.${source.id}`,"PATCH",{last_checked_at:new Date().toISOString(),last_status:"error"});}catch{}
  return res.status(502).json({ok:false,error:message});
 }
}
