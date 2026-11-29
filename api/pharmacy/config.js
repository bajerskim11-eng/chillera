export default async function handler(req,res){
 if(req.method!=="GET")return res.status(405).json({error:"Method not allowed"});
 const url=process.env.SUPABASE_URL,anon=process.env.SUPABASE_ANON_KEY;
 if(!url||!anon)return res.status(503).json({error:"Set SUPABASE_URL and SUPABASE_ANON_KEY in Vercel Preview environment"});
 res.setHeader("Cache-Control","no-store");
 return res.status(200).json({supabaseUrl:url,supabaseAnonKey:anon});
}
