const ALLOWED_ORIGINS=["https://bankprep-zeta.vercel.app"];
const hits=new Map();
function limited(ip){const now=Date.now(),recent=(hits.get(ip)||[]).filter(t=>now-t<60000);recent.push(now);hits.set(ip,recent);return recent.length>5}
const SYSTEM="You are a careful bank-exam tutor. Explain the correct answer simply and step by step, then give one shortcut if useful. Keep the answer under 120 words. If the supplied correct answer appears wrong, clearly say so and show the correction. Do not invent facts.";
module.exports=async function handler(req,res){
 if(req.method!=="POST")return res.status(405).json({error:"POST only"});
 const origin=req.headers.origin||"";if(!ALLOWED_ORIGINS.includes(origin))return res.status(403).json({error:"Forbidden"});
 const ip=String(req.headers["x-forwarded-for"]||"").split(",")[0].trim()||"unknown";if(limited(ip))return res.status(429).json({error:"Too many requests. Wait a minute."});
 const key=process.env.ANTHROPIC_API_KEY,model=process.env.ANTHROPIC_MODEL;
 if(!key||!model)return res.status(503).json({error:"AI explanation is not configured yet."});
 const {question,options,correctIndex,userIndex}=req.body||{};
 const validOptions=Array.isArray(options)&&options.length>=2&&options.length<=5&&options.every(x=>typeof x==="string"&&x.length<=300);
 if(typeof question!=="string"||!question.trim()||question.length>1200||!validOptions||!Number.isInteger(correctIndex)||correctIndex<0||correctIndex>=options.length||(userIndex!=null&&(!Number.isInteger(userIndex)||userIndex<0||userIndex>=options.length)))return res.status(400).json({error:"Invalid input"});
 const letters=["A","B","C","D","E"];
 const prompt=["Question: "+question,"Options: "+options.map((x,i)=>letters[i]+") "+x).join(" | "),"Marked correct: "+letters[correctIndex],userIndex==null?"":"Learner chose: "+letters[userIndex]].filter(Boolean).join("\n");
 try{const r=await fetch("https://api.anthropic.com/v1/messages",{method:"POST",headers:{"content-type":"application/json","x-api-key":key,"anthropic-version":"2023-06-01"},body:JSON.stringify({model,max_tokens:400,system:SYSTEM,messages:[{role:"user",content:prompt}]})});if(!r.ok)return res.status(502).json({error:"AI service error"});const data=await r.json(),explanation=(data.content||[]).filter(x=>x.type==="text").map(x=>x.text).join("\n").trim();if(!explanation)return res.status(502).json({error:"No explanation returned"});return res.status(200).json({explanation})}catch{return res.status(502).json({error:"AI service unavailable"})}
};
