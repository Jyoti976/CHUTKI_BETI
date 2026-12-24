import {createAuth} from './auth.mjs';
import {limit,indiaTime} from './budget.mjs';
import http from 'node:http';
import {DatabaseSync} from 'node:sqlite';
import {createHash,timingSafeEqual} from 'node:crypto';
const {TOKEN_HASH,OPENAI_API_KEY,DB_PATH,DAILY_CALLS,PORT}=process.env;
// Require an owner-supplied conservative price ceiling in micro-USD per
// million tokens. Reserve a full request at that ceiling before the API call.
const [usdLimit,inputRate,outputRate]=['DAILY_MICRO_USD','INPUT_MICRO_USD_PER_M','OUTPUT_MICRO_USD_PER_M'].map(k=>Number(process.env[k]));
const budget=limit(Number(process.env.DAILY_INR),usdLimit);
if(![budget,inputRate,outputRate].every(v=>Number.isSafeInteger(v)&&v>0&&v<=1e9))throw Error('Configure limits');
const reservePrice=Math.ceil((8192*inputRate+320*outputRate)/1e6);
const cap=Number(DAILY_CALLS);
if (!/^[0-9a-f]{64}$/.test(TOKEN_HASH??'') || !OPENAI_API_KEY || (!process.env.DATABASE_URL && !DB_PATH?.startsWith('/')) ||
 !Number.isInteger(cap)||cap<1||cap>500) throw Error('Missing or invalid private configuration');
process.umask(0o077);
async function connect() {
 if(process.env.DATABASE_URL){
   const {openLedger}=await import('./ledger.mjs');
   return (await openLedger(process.env.DATABASE_URL)).reserve;
 }
 if(process.env.RENDER)throw Error('PostgreSQL required on Render');
 const db=new DatabaseSync(DB_PATH);
db.exec('CREATE TABLE IF NOT EXISTS usage(period TEXT PRIMARY KEY,n INTEGER NOT NULL)');
return function reserve(period,max,amount=1){
 if(amount>max)return false;
 return db.prepare('INSERT INTO usage VALUES(?,?) ON CONFLICT(period) DO UPDATE SET n=n+excluded.n WHERE n+excluded.n<=?').run(period,amount,max).changes===1;
}
}
const reserve=await connect();
const auth=createAuth(process.env,reserve);
export const server=http.createServer(async(req,res)=>{
 const send=(status,answer='')=>{
 res.writeHead(status,{'Content-Type':'application/json','Cache-Control':'no-store'});
 res.end(JSON.stringify({answer}));
 };
 if(req.method==="GET"&&req.url==="/health"){res.writeHead(200,{"Content-Type":"application/json","Cache-Control":"no-store"});res.end(JSON.stringify({service:"chutki-beti",chat:true}));return;}
 if(req.method==='POST'&&req.url.startsWith('/auth/'))return auth.handle(req,res);
 if(req.method!=='POST'||req.url!=='/chat')return send(404);
 const token=req.headers.authorization?.match(/^Bearer ([a-f0-9]{64})$/)?.[1];
 const legacy=token && timingSafeEqual(createHash('sha256').update(token).digest(),Buffer.from(TOKEN_HASH,'hex'));
 if(!legacy && !await auth.authorized(req.headers.authorization?.match(/^Bearer (.+)$/)?.[1]))return send(401);
 let body='';
 try{
 req.setEncoding('utf8');
 for await(const chunk of req){body+=chunk;if(body.length>8192)return send(413);}
 const {message}=JSON.parse(body);
 if(typeof message!=='string'||!message.trim()||message.length>1500)return send(400);
 }catch{return send(400);}
 try{
 const now=indiaTime();
 if(!await reserve(now.slice(0,16),5)||!await reserve(now.slice(0,10),cap)||!await reserve('cost:'+now.slice(0,10),budget,reservePrice))return send(429);
 }catch{return send(503);}
 try{
 const response=await fetch('https://api.openai.com/v1/responses',{
 method:'POST',headers:{Authorization:'Bearer '+OPENAI_API_KEY,'Content-Type':'application/json'},
 body:JSON.stringify({model:'gpt-4o-mini',store:false,max_output_tokens:320,
 instructions:'You are Chutki Beti, a respectful, warm daughter-like assistant. Reply briefly in the user language including Hindi, Odia, Bengali, Telugu, Tamil or English. Translate or draft when requested. You have no device tools. Never claim actions, execute transactions, request secrets or invent live app facts.',
 input:JSON.parse(body).message}),signal:AbortSignal.timeout(18000)});
 if(!response.ok)return send(502);
 const data=await response.json();
 if(data.usage){
 const date=indiaTime().slice(0,10);
 for(const field of ['input_tokens','output_tokens']){
 const value=data.usage[field];
 if(Number.isSafeInteger(value)&&value>0)await reserve(field+':'+date,Number.MAX_SAFE_INTEGER,value);
 }
 }
 const answer=data.output.flatMap(o=>o.content??[]).find(c=>c.type==='output_text')?.text;
 return answer?send(200,answer):send(502);
 }catch{return send(503);}
});
server.requestTimeout=12000;
if(PORT)server.listen(Number(PORT),process.env.TRUST_TLS_PROXY==='yes'?'0.0.0.0':'127.0.0.1');
