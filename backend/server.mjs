import {conversation} from './dialogue.mjs';
import {provider} from './provider-config.mjs';
import {restricted} from './policy.mjs';
import {createBrain,readAnswer} from './brain.mjs';
const brain=createBrain(provider);
import {createAuth} from './auth.mjs';
import {charge,meter,sqliteMeter,limit,indiaTime,requestCeiling} from './budget.mjs';
import http from 'node:http';
import {DatabaseSync} from 'node:sqlite';
import {createHash,createHmac,timingSafeEqual} from 'node:crypto';
const {TOKEN_HASH,DB_PATH,DAILY_CALLS,PORT}=process.env;
// Require an owner-supplied conservative price ceiling in micro-USD per
// million tokens. Reserve a full request at that ceiling before the API call.
const [usdLimit,inputRate,outputRate]=['DAILY_MICRO_USD','INPUT_MICRO_USD_PER_M','OUTPUT_MICRO_USD_PER_M'].map(k=>Number(process.env[k]));
const budget=brain?limit(Number(process.env.DAILY_INR),usdLimit):0;
if(brain && ![budget,inputRate,outputRate].every(v=>Number.isSafeInteger(v)&&v>0&&v<=1e9))throw Error('Configure limits');
const reservePrice=brain?requestCeiling(inputRate,outputRate):0;
const cap=Number(DAILY_CALLS);
if ((!process.env.DATABASE_URL && !DB_PATH?.startsWith('/')) ||
 (brain && (!Number.isInteger(cap)||cap<1||cap>500))) throw Error('Missing or invalid private configuration');
process.umask(0o077);
async function connect() {
 if(process.env.DATABASE_URL){
   const {openLedger}=await import('./ledger.mjs');
   return openLedger(process.env.DATABASE_URL);
 }
 if(process.env.RENDER)throw Error('PostgreSQL required on Render');
 const db=new DatabaseSync(DB_PATH);
db.exec('CREATE TABLE IF NOT EXISTS usage(period TEXT PRIMARY KEY,n INTEGER NOT NULL)');
function reserve(period,max,amount=1){
 if(amount>max)return false;
 return db.prepare('INSERT INTO usage VALUES(?,?) ON CONFLICT(period) DO UPDATE SET n=n+excluded.n WHERE n+excluded.n<=?').run(period,amount,max).changes===1;
}
 const stamp=db.prepare('INSERT INTO usage VALUES(?,?) ON CONFLICT(period) DO UPDATE SET n=excluded.n WHERE n+60000<=excluded.n');
 const revoked=db.prepare('SELECT 1 FROM usage WHERE period=? AND n>0');
 db.exec('CREATE TABLE IF NOT EXISTS otp_window(account TEXT PRIMARY KEY, device TEXT NOT NULL, issued INTEGER NOT NULL)');
 const issue=db.prepare('INSERT INTO otp_window VALUES(?,?,?) ON CONFLICT(account) DO UPDATE SET device=excluded.device,issued=excluded.issued');
 const lookup=db.prepare('SELECT issued FROM otp_window WHERE account=? AND device=?');
 const consume=db.prepare('DELETE FROM otp_window WHERE account=? AND device=? AND issued=?');
 const challenges={
   issue:(account,device,issued)=>issue.run(account,device,issued),
   lookup:(account,device)=>lookup.get(account,device)?.issued,
   consume:(account,device,issued)=>consume.run(account,device,issued).changes===1
 };
 return {accounting:sqliteMeter(db),reserve,challenges,isRevoked:key=>Boolean(revoked.get(key)),cooldown:(key,now)=>stamp.run(key,now).changes===1};
}
const {accounting,reserve,cooldown,isRevoked,challenges}=await connect();
const auth=createAuth(process.env,reserve,cooldown,isRevoked,challenges);
export const server=http.createServer(async(req,res)=>{
 const send=(status,answer='',extra={})=>{
 if(res.destroyed||res.writableEnded)return;
 res.writeHead(status,{'Content-Type':'application/json','Cache-Control':'no-store'});
 res.end(JSON.stringify({answer,...extra}));
 };
 if(req.method==="GET"&&req.url==="/health"){res.writeHead(200,{"Content-Type":"application/json","Cache-Control":"no-store"});res.end(JSON.stringify({service:'chutki-beti',protocol:2,chat:Boolean(brain),emailConfigured:auth.configured}));return;}
 if(req.method==='GET'&&req.url==='/ready'){
   try{
     await accounting.spent(['ready']);
     return send(brain&&auth.configured?200:503);
   }catch{return send(503);}
 }
 if(req.method==='POST'&&req.url.startsWith('/auth/'))return auth.handle(req,res);
 const balance=req.method==='GET'&&req.url==='/budget';
 if(!balance&&(req.method!=='POST'||req.url!=='/chat'))return send(404);
 if(!brain)return send(503);
 const token=req.headers.authorization?.match(/^Bearer ([a-f0-9]{64})$/)?.[1];
 const legacy=process.env.ALLOW_LEGACY_TRIAL==='yes' && /^[0-9a-f]{64}$/.test(TOKEN_HASH??'') && token && timingSafeEqual(createHash('sha256').update(token).digest(),Buffer.from(TOKEN_HASH,'hex'));
 const account=legacy?'trial':await auth.identity(req.headers.authorization?.match(/^Bearer (.+)$/)?.[1]);
 if(!account)return send(401);
 if(balance){
   try{
     const state=await meter(accounting,account,indiaTime().slice(0,10),budget,reservePrice).remaining();
     res.writeHead(200,{'Content-Type':'application/json','Cache-Control':'no-store'});
     return res.end(JSON.stringify(state));
   }catch{return send(503);}
 }
 let body='',input;
 try{
 req.setEncoding('utf8');
 for await(const chunk of req){body+=chunk;if(Buffer.byteLength(body)>8192)return send(413);}
 const {message}=JSON.parse(body);
 if(typeof message!=='string'||!message.trim()||message.length>1500)return send(400);
 if(restricted(message))return send(403);
 input=conversation(JSON.parse(body));
 }catch{return send(400);}
 let settle,day,wallet;
 try{
 const now=indiaTime();
 day=now.slice(0,10);
 // Refuse a repeated submission without caching private prompts or responses.
 const id=req.headers['idempotency-key'];
 // Only a verified, explicitly enabled old trial client may omit this header.
 const oldRequest=legacy && id===undefined;
 if(!oldRequest && (typeof id!=='string'||!/^[a-f0-9]{32}$/.test(id)))return send(400);
 if(!await reserve(now.slice(0,16),5))return send(429);
 if(oldRequest){
   // No raw message, token or response stored. Atomic across server replicas.
   const fingerprint=createHmac('sha256',token).update(JSON.parse(body).message.trim()).digest('hex');
   if(!await cooldown('legacy-chat:'+fingerprint,Date.now()))return send(409);
 }else{
   // Retain the v2 replay guard while rolling between old and new replicas.
   const oldKey=createHash('sha256').update(req.headers.authorization).update(id).digest('hex');
   if(!await reserve('chat:'+oldKey,1))return send(409);
   const key=createHash('sha256').update(account).update(id).digest('hex');
   if(!await reserve('chat:'+key,1))return send(409);
 }
 if(!await reserve(day,cap))return send(429);
 if(res.destroyed)return;
 wallet=meter(accounting,account,day,budget,reservePrice);
 settle=await wallet.reserve();
 if(!settle)return send(429);
 }catch{return send(503);}
 try{
 if(res.destroyed)return;
 const controller=new AbortController();
 res.once('close',()=>controller.abort());
 const data=await brain(input,AbortSignal.any([controller.signal,AbortSignal.timeout(18000)]));
 if(!data)return send(502);
 if(data.usage){
 const date=day;
 await settle(charge(data.usage,inputRate,outputRate));
 for(const field of ['input_tokens','output_tokens']){
 const value=data.usage[field];
 if(Number.isSafeInteger(value)&&value>0){
   await reserve(field+':'+date,Number.MAX_SAFE_INTEGER,value);
   await reserve(field+':'+date+':'+account,Number.MAX_SAFE_INTEGER,value);
 }
 }
 }
 const answer=readAnswer(data);
 if(!answer)console.warn('chat_provider','no_text');
 if(!answer)return send(502);
 const balance=await wallet.remaining().catch(()=>null);
 return send(200,answer,{balance});
 }catch{return send(503);}
});
server.requestTimeout=12000;
if(PORT)server.listen(Number(PORT),process.env.TRUST_TLS_PROXY==='yes'?'0.0.0.0':'127.0.0.1');
