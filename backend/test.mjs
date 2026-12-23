import {createHash} from 'node:crypto';
import assert from 'node:assert/strict';
const token='a'.repeat(64);
Object.assign(process.env,{TOKEN_HASH:createHash('sha256').update(token).digest('hex'),OPENAI_API_KEY:'fake',DAILY_CALLS:'2',DB_PATH:'/tmp/trial-'+process.pid,PORT:''});
const {server}=await import('./server.mjs');
const request=fetch;
global.fetch=async()=>Response.json({output:[{content:[{type:'output_text',text:'Hello'}]}]});
server.listen(0,'127.0.0.1',async()=>{
 const post=async(t=token,message='Hi')=>request('http://127.0.0.1:'+server.address().port+'/chat',{method:'POST',headers:{Authorization:'Bearer '+t},body:JSON.stringify({message})});
 try{
 assert.equal((await post('b'.repeat(64))).status,401);
 assert.equal((await post(token,'')).status,400);
 assert.deepEqual(await (await post()).json(),{answer:'Hello'});
 global.fetch=async()=>{throw Error()};
 assert.equal((await post()).status,503);
 assert.equal((await post()).status,429);
 console.log('5 assertions passed');
 }finally{server.close();}
});
