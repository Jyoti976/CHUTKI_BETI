import assert from 'node:assert/strict';
import {Readable} from 'node:stream';
import {createAuth} from './auth.mjs';

const email='owner@example.org',phone='+919876543210';
const env={AUTH_URL:'https://example.supabase.co',AUTH_PUBLISHABLE_KEY:'sb_publishable_fake',AUTH_CONTACTS:email+','+phone};
const auth=createAuth(env,async()=>true);
const user={email,email_confirmed_at:'2026-01-01'};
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
 req.url='/auth/'+op;
 let status,result;
 await provider.handle(req,{writeHead(n){status=n;},end(value){result=JSON.parse(value);}});
 return {status,result};
}
assert.equal((await request('send',{contact:phone})).status,501);
assert.equal((await request('send',{contact:'other@example.org'})).status,200);
assert.equal(calls,0);
assert.equal((await request('send',{contact:email})).status,200);
assert.equal((await request('verify',{contact:email,code:'000000'})).status,401);
assert.equal((await request('verify',{contact:email,code:'123456'})).result.access,'eyJfake.body.sig');
assert.equal((await request('verify',{contact:email,code:'123456'})).status,401);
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
