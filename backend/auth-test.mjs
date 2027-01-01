import assert from 'node:assert/strict';
import {Readable} from 'node:stream';
import {createAuth,validWindow} from './auth.mjs';

const email='owner@example.org',phone='+919876543210';
const env={AUTH_URL:'https://example.supabase.co',AUTH_PUBLISHABLE_KEY:'sb_publishable_fake',AUTH_CONTACTS:email+','+phone};
assert.equal(validWindow(1000,999),false);
assert.equal(validWindow(1000,300999),true);
assert.equal(validWindow(1000,301000),false);
let issued;
const challenges={
 issue: (a,d,t)=>{issued=t;},
 lookup: ()=>issued,
 consume: ()=>{issued=undefined;return true;}
};
const sent=new Set();
const revoked=new Set();
const auth=createAuth(env,async key=>{
 if(key.startsWith('revoked:'))revoked.add(key);
 return true;
},async key=>{if(sent.has(key))return false;sent.add(key);return true;},key=>revoked.has(key),challenges);
const user={id:'fixture',email,email_confirmed_at:'2026-01-01'};
let used=false,calls=0;
global.fetch=async(url,options)=>{
 calls++;
 if(url.endsWith('/user'))return Response.json(user);
 const body=JSON.parse(options.body);
 if(url.endsWith('/otp')){assert.deepEqual(body,{email,create_user:true});return Response.json({});}
 if(url.endsWith('/verify')){
   if(used||body.token!=='123456'||body.email!==email)return Response.json({}, {status:403});
   used=true;
 }
 return Response.json({user,access_token:'eyJfake.body.sig',refresh_token:'refresh',expires_in:3600});
};
async function request(op,data,provider=auth){
 const req=Readable.from([JSON.stringify(data)]);
 req.headers={'x-install-id':'0'.repeat(32)};
 req.socket={remoteAddress:'127.0.0.1'};
 req.url='/auth/'+op;
 let status,result;
 await provider.handle(req,{writeHead(n){status=n;},end(value){result=JSON.parse(value);}});
 return {status,result};
}
assert.equal((await request('send',{contact:phone})).status,501);
assert.equal((await request('send',{contact:'other@example.org'})).status,200);
assert.equal((await request('send',{contact:'other@example.org'})).status,429);
assert.equal(calls,0);
assert.equal((await request('send',{contact:email})).status,200);
assert.equal((await request('verify',{contact:email,code:'000000'})).status,401);
assert.equal((await request('verify',{contact:email,code:'123456'})).result.access,'eyJfake.body.sig');
assert.equal((await request('verify',{contact:email,code:'123456'})).status,401);
assert.equal((await request('send',{contact:email})).status,429);
assert.equal(await auth.authorized('eyJfake.body.sig'),true);
user.email_confirmed_at=null;
assert.equal(await auth.authorized('eyJfake.body.sig'),false);
assert.equal((await request('refresh',{refresh:'refresh'})).status,401);
assert.equal((await request('send',{contact:email},createAuth(env,async()=>false))).status,429);
assert.equal((await request('send',{contact:email},createAuth({},async()=>true))).status,503);
console.log('Mock OTP checks passed');
const {readFileSync}=await import('node:fs');
const template=readFileSync(new URL('./email-otp.html',import.meta.url),'utf8');
assert.equal(template.split('{{ .Token }}').length,2);
assert.doesNotMatch(template,/ConfirmationURL|href=|src=/);

const disabled=createAuth({...env,AUTH_SMS:'yes'},async()=>true);
assert.equal((await request('send',{contact:phone},disabled)).status,501);
let loggedOut=false;
global.fetch=async(url,options)=>{
 assert.equal(options.redirect,'error');
 if(url.endsWith('/logout?scope=local')){
   assert.equal(options.headers.Authorization,'Bearer fixture');
   loggedOut=true;
   return new Response(null,{status:204});
 }
 if(url.endsWith('/verify'))return Response.json({},{status:410});
 throw Error('offline');
};
issued=Date.now();
assert.equal((await request('verify',{contact:email,code:'123456'})).status,401);
assert.equal((await request('refresh',{refresh:'fixture'})).status,503);
assert.equal((await request('logout',{access:'fixture'})).status,200);
assert.equal(loggedOut,true);
console.log('Mock expiry, network failure and logout passed');

user.email_confirmed_at='2026-01-01';
global.fetch=async url=>url.endsWith('/user')?Response.json(user):new Response(null,{status:204});
assert.equal(await auth.authorized('eyJfake.body.sig'),true);
assert.equal((await request('logout',{access:'eyJfake.body.sig'})).status,200);
assert.equal(await auth.authorized('eyJfake.body.sig'),false);
assert.equal(await auth.authorized('eyJother.body.sig'),true);
console.log('Revoked bearer denied despite successful provider user lookup');
