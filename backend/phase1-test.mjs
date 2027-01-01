import {strict as assert} from 'node:assert';
import {once} from 'node:events';
import {mkdtempSync} from 'node:fs';
import {join} from 'node:path';
import {tmpdir} from 'node:os';
import {charge} from './budget.mjs';
import {conversation} from './dialogue.mjs';
for(const usage of [null,{}, {input_tokens:1,output_tokens:-1},{input_tokens:8193,output_tokens:2}]){
 assert.equal(charge(usage,150000,600000),null);
}
assert.throws(()=>conversation({message:'yes',previous:['ok','open UPI']}));
assert.throws(()=>conversation({message:'yes',previous:[{role:'system'},'ok']}));
for(const name of ['DATABASE_URL','RENDER','PORT','ALLOW_LEGACY_TRIAL'])delete process.env[name];
Object.assign(process.env,{AUTH_PUBLISHABLE_KEY:'sb_publishable_fake',AUTH_CONTACTS:'sample@example.org',AUTH_URL:'https://example.supabase.co',
 DB_PATH:join(mkdtempSync(join(tmpdir(),'phase1-')),'db'),APPROVED_MODEL:'gpt-4o-mini',OPENAI_API_KEY:'fixture',DAILY_INR:'10',DAILY_CALLS:'10',DAILY_MICRO_USD:'80000',INPUT_MICRO_USD_PER_M:'1000000',OUTPUT_MICRO_USD_PER_M:'1000000'});
const {server}=await import('./server.mjs');
const request=fetch;
let payload;
global.fetch=async(url,opts)=>{
 if(url.endsWith('/user'))return Response.json({id:'one',email:'sample@example.org',email_confirmed_at:'yes'});
 payload=JSON.parse(opts.body);
 return Response.json({usage:{input_tokens:100,output_tokens:60},output:[{content:[{type:'output_text',text:'blue'}]}]});
};
server.listen(0,'127.0.0.1');
await once(server,'listening');
const base='http://127.0.0.1:'+server.address().port;
const headers={Authorization:'Bearer eyJfake.test.a','Idempotency-Key':'c'.repeat(32)};
try{
 assert.equal((await request(base+'/ready')).status,200);
 assert.equal((await request(base+'/budget')).status,401);
 const post=()=>request(base+'/chat',{method:'POST',headers,body:JSON.stringify({message:'why',previous:['sky','blue']})});
 const reply=await (await post()).json();
 assert.equal(reply.answer,'blue');
 assert.equal(reply.balance.remainingPaise,998);
 assert.equal(payload.store,false);
 assert.deepEqual(payload.input.map(v=>v.role),['user','assistant','user']);
 headers.Authorization='Bearer eyJnew.test.b';
 assert.equal((await post()).status,409);
 assert.deepEqual(await (await request(base+'/budget',{headers})).json(),reply.balance);
 console.log('Readiness, scoped budget, settlement, follow-up and replay passed');
}finally{server.close();}
