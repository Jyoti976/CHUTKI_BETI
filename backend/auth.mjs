// Optional, invite-only OTP sign-in. Never log identifiers, codes or sessions.
import {createHash} from 'node:crypto';
const digest=value=>createHash('sha256').update(value).digest('hex');
export function validWindow(issued,now){
  return Number.isSafeInteger(issued) && issued>0 && now>=issued && now-issued<300000;
}
export function createAuth(env, reserve, cooldown, isRevoked, challenges) {
 const {AUTH_URL:url,AUTH_PUBLISHABLE_KEY:key}=env;
 const allowed=new Set((env.AUTH_CONTACTS||'').toLowerCase().split(',').map(s=>s.trim()).filter(Boolean));
 const enabled=/^https:\/\/[a-z0-9]+\.supabase\.co$/.test(url||'') && key?.startsWith('sb_publishable_') && allowed.size>0;
 const approved=user=>Boolean(user?.email_confirmed_at && allowed.has(user.email?.toLowerCase()));
 async function call(path,body,token){
   const headers={apikey:key,'Content-Type':'application/json'};
   if(token)headers.Authorization='Bearer '+token;
   const response=await fetch(url+'/auth/v1/'+path,{method:body?'POST':'GET',headers,
     body:body?JSON.stringify(body):undefined,signal:AbortSignal.timeout(9000),redirect:'error'});
   if(!response.ok)throw response.status;
   return response.status===204?{}:response.json();
 }
 return {
   configured:Boolean(enabled),
   async authorized(token){return Boolean(await this.identity(token));},
   async identity(token){
     if(!enabled || !token || token.length>4096 || !/^eyJ[\w-]+\.[\w-]+\.[\w-]+$/.test(token))return false;
     try{
       if(!await reserve('identity:'+Math.floor(Date.now()/60000),40))return false;
       const user=await call('user',null,token);
       if(!approved(user)||typeof user.id!=='string'||!user.id||await isRevoked('revoked:'+digest(token)))return false;
       return digest(user.id);
     }catch{return false;}
   },
   async handle(req,res){
     const reply=(status,data={})=>{
       res.writeHead(status,{'Content-Type':'application/json','Cache-Control':'no-store'});
       res.end(JSON.stringify(data));
     };
     if(!enabled)return reply(503);
     const op=req.url.slice(6);
     if(!['send','verify','refresh','logout'].includes(op))return reply(404);
     try{
       let raw='';
       req.setEncoding('utf8');
       for await(const part of req){raw+=part;if(raw.length>8192)return reply(413);}
       const {contact,code,refresh,access}=JSON.parse(raw);
       const now=Date.now();
       if(!await reserve('auth:'+op+':'+Math.floor(now/60000),op==='send'?4:15))return reply(429);
       if(op==='logout'){
         if(typeof access!=='string'||!access)return reply(400);
         if(access.length>4096)return reply(400);
         // Block this exact bearer here even if the provider is offline.
         const key='revoked:'+digest(access);
         if(!await reserve(key,1) && !await isRevoked(key))return reply(503);
         await call('logout?scope=local',{},access);
         return reply(200);
       }
       let result;
       if(op==='refresh'){
         if(typeof refresh!=='string'||!refresh)return reply(400);
         result=await call('token?grant_type=refresh_token',{refresh_token:refresh});
       }else{
         if(typeof contact!=='string'||contact.length>254)return reply(400);
         const id=contact.trim().toLowerCase();
         const phone=/^\+[1-9]\d{7,14}$/.test(id);
         if(phone)return reply(501);
         if(!/^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(id))return reply(400);
         const device=req.headers?.['x-install-id'];
         if(typeof device!=='string'||!/^[a-f0-9]{32}$/.test(device))return reply(400);
         const window=Math.floor(now/600000);
         // Never trust forwarded headers supplied by clients.
         for(const [kind,value,cap] of [['peer',req.socket.remoteAddress,30],['device',device,10]]) {
           if(!await reserve([op,kind,digest(value),window].join(':'),cap))return reply(429);
         }

         const account=digest(id);
         if(!await reserve([op,account,window].join(':'),6))return reply(429);
         const target={email:id};
         if(op==='send'){
           if(!await cooldown('resend:'+account,now))return reply(429);
           if(!allowed.has(id))return reply(200);
           if(!await reserve('otp:'+Math.floor(now/86400000),20))return reply(429);
           // Never store the code. A successful delivery request supersedes earlier attempts.
           await call('otp',{...target,create_user:true});
           await challenges.issue(account,digest(device),now);
           return reply(200);
         }
         if(!allowed.has(id))return reply(401);
         if(typeof code!=='string'||!/^\d{6,10}$/.test(code))return reply(400);
         const deviceHash=digest(device);
         const issued=await challenges.lookup(account,deviceHash);
         if(!validWindow(issued,now))return reply(401);
         result=await call('verify',{...target,type:'email',token:code});
         if(!validWindow(issued,Date.now()) ||
            !await challenges.consume(account,deviceHash,issued))return reply(401);
       }
       if(!approved(result.user)||typeof result.user.id!=='string'||!/^[a-zA-Z0-9_-]{1,128}$/.test(result.user.id)||(op==='verify'&&result.user.email.toLowerCase()!==contact.trim().toLowerCase())||result.expires_in<=0||!result.access_token||!result.refresh_token||!Number.isSafeInteger(result.expires_in)||result.expires_in>86400||typeof result.access_token!=='string'||typeof result.refresh_token!=='string'||result.refresh_token.length>4096||result.access_token.length>4096)return reply(401);
       if(await isRevoked('revoked:'+digest(result.access_token)))return reply(401);
       return reply(200,{subject:result.user.id,access:result.access_token,refresh:result.refresh_token,ttl:result.expires_in});
     }catch(e){return reply(e===429?429:e instanceof SyntaxError?400:e>=400&&e<500?401:503);}
   }
 };
}
