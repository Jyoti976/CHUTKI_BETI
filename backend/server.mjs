import http from 'node:http';
import {DatabaseSync} from 'node:sqlite';
import {createHash,timingSafeEqual} from 'node:crypto';
const {TOKEN_HASH,OPENAI_API_KEY,DB_PATH,DAILY_CALLS,PORT}=process.env;
const cap=Number(DAILY_CALLS);
if (!/^[0-9a-f]{64}$/.test(TOKEN_HASH??'') || !OPENAI_API_KEY || !DB_PATH?.startsWith('/') ||
 !Number.isInteger(cap)||cap<1||cap>500) throw Error('Missing or invalid private configuration');
process.umask(0o077);
const db=new DatabaseSync(DB_PATH);
db.exec('CREATE TABLE IF NOT EXISTS usage(period TEXT PRIMARY KEY,n INTEGER NOT NULL)');
function reserve(period,max){
 return db.prepare('INSERT INTO usage VALUES(?,1) ON CONFLICT(period) DO UPDATE SET n=n+1 WHERE n<?').run(period,max).changes===1;
}
export const server=http.createServer(async(req,res)=>{
 const send=(status,answer='')=>{
 res.writeHead(status,{'Content-Type':'application/json','Cache-Control':'no-store'});
 res.end(JSON.stringify({answer}));
 };
 if(req.method!=='POST'||req.url!=='/chat')return send(404);
 const token=req.headers.authorization?.match(/^Bearer ([a-f0-9]{64})$/)?.[1];
 if(!token||!timingSafeEqual(createHash('sha256').update(token).digest(),Buffer.from(TOKEN_HASH,'hex')))return send(401);
 let body='';
 try{
 req.setEncoding('utf8');
 for await(const chunk of req){body+=chunk;if(body.length>8192)return send(413);}
 const {message}=JSON.parse(body);
 if(typeof message!=='string'||!message.trim()||message.length>1500)return send(400);
 const now=new Date().toISOString();
 if(!reserve(now.slice(0,16),5)||!reserve(now.slice(0,10),cap))return send(429);
 }catch{return send(400);}
 try{
 const response=await fetch('https://api.openai.com/v1/responses',{
 method:'POST',headers:{Authorization:'Bearer '+OPENAI_API_KEY,'Content-Type':'application/json'},
 body:JSON.stringify({model:'gpt-4o-mini',store:false,max_output_tokens:320,
 instructions:'You are Chutki Beti, a respectful, warm daughter-like assistant. Reply briefly in the user language including Hindi, Odia, Bengali, Telugu, Tamil or English. Translate or draft when requested. You have no device tools. Never claim actions, execute transactions, request secrets or invent live app facts.',
 input:JSON.parse(body).message}),signal:AbortSignal.timeout(18000)});
 if(!response.ok)return send(502);
 const answer=(await response.json()).output.flatMap(o=>o.content??[]).find(c=>c.type==='output_text')?.text;
 return answer?send(200,answer):send(502);
 }catch{return send(503);}
});
server.requestTimeout=12000;
if(PORT)server.listen(Number(PORT),'127.0.0.1');
