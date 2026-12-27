import assert from 'node:assert/strict';
import {once} from 'node:events';
import {mkdtempSync} from 'node:fs';
import {tmpdir} from 'node:os';
import {join} from 'node:path';
for(const name of ['OPENAI_API_KEY','APPROVED_MODEL','DATABASE_URL','RENDER','TOKEN_HASH','PORT'])delete process.env[name];
Object.assign(process.env,{
 DB_PATH:join(mkdtempSync(join(tmpdir(),'otp-test-')),'fixture.db'),
 AUTH_URL:'https://example.supabase.co',AUTH_PUBLISHABLE_KEY:'sb_publishable_fake',
 AUTH_CONTACTS:'fixture@example.org'
});
const {server}=await import('./server.mjs');
const request=fetch;
let sends=0;
global.fetch=async()=>{sends++;return Response.json({});};
server.listen(0,'127.0.0.1');
await once(server,'listening');
const post=async(path)=>request('http://127.0.0.1:'+server.address().port+path,{
 method:'POST',headers:{'x-install-id':'a'.repeat(32)},
 body:JSON.stringify({contact:'fixture@example.org'})
});
try{
 assert.equal((await post('/chat')).status,503);
 assert.equal((await post('/auth/send')).status,200);
 assert.equal((await post('/auth/send')).status,429);
 assert.equal(sends,1);
 console.log('Email-only startup and SQLite cooldown passed');
}finally{server.close();}
