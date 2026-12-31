import assert from 'node:assert/strict';
import {once} from 'node:events';
import {createHash,randomBytes} from 'node:crypto';
import {mkdtempSync} from 'node:fs';
import {tmpdir} from 'node:os';
import {join} from 'node:path';
const token=randomBytes(32).toString('hex');
for(const key of ['DATABASE_URL','PORT','RENDER','AUTH_URL','ALLOW_LEGACY_TRIAL'])delete process.env[key];
Object.assign(process.env,{
 DB_PATH:join(mkdtempSync(join(tmpdir(),'compat-')),'trial.db'),
 OPENAI_API_KEY:'fixture',APPROVED_MODEL:'gpt-4o-mini',
 TOKEN_HASH:createHash('sha256').update(token).digest('hex'),
 DAILY_CALLS:'5',DAILY_INR:'10',DAILY_MICRO_USD:'80000',
 INPUT_MICRO_USD_PER_M:'1000000',OUTPUT_MICRO_USD_PER_M:'1000000'
});
const {server}=await import('./server.mjs');
const request=fetch;
let calls=0;
global.fetch=async()=>{calls++;return Response.json({output:[{content:[{type:'output_text',text:'OK'}]}]});};
server.listen(0,'127.0.0.1');
await once(server,'listening');
const post=(message,headers={})=>request('http://127.0.0.1:'+server.address().port+'/chat',{
 method:'POST',headers:{Authorization:'Bearer '+token,...headers},body:JSON.stringify({message})});
try{
 assert.equal((await post('Hello')).status,401);
 process.env.ALLOW_LEGACY_TRIAL='yes';
 assert.equal((await post('Hello',{Authorization:'Bearer invalid'})).status,401);
 assert.equal((await post('Hi',{'Idempotency-Key':'broken'})).status,400);
 assert.equal((await post('open UPI')).status,403);
 const results=await Promise.all([post('Hello'),post(' Hello ')]);
 assert.deepEqual(results.map(r=>r.status).sort(),[200,409]);
 assert.equal(calls,1);
 assert.equal((await post('new question')).status,200);
 assert.equal(calls,2);
 console.log('Old trial opt-in, invalid access, finance denial and duplicate checks passed');
}finally{server.close();}
