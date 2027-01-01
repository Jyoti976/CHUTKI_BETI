import assert from 'node:assert/strict';
import {createBrain,readAnswer} from './brain.mjs';
const original=global.fetch, warn=console.warn;
const brain=createBrain({OPENAI_API_KEY:'synthetic',APPROVED_MODEL:'gpt-4o-mini'});
try{
 for(const [status,code,category] of [[401,'private','credentials'],[403,'private','access'],[404,'model_not_found','model'],[429,'insufficient_quota','quota'],[429,'private','rate'],[503,'private','upstream'],[400,'private','rejected']]){
   const logs=[];
   console.warn=(...args)=>logs.push(args);
   global.fetch=async()=>Response.json({error:{code,message:'private'}},{status});
   assert.equal(await brain('synthetic question'),null);
   assert.deepEqual(logs,[['chat_provider',status,category]]);
 }
 assert.equal(readAnswer({output:[{content:[{type:'output_text',text:' '},{type:'output_text',text:' Hello '}]}]}),'Hello');
 assert.equal(readAnswer({output:[{content:[{type:'refusal',refusal:'declined'}]}]}),'declined');
 assert.equal(readAnswer({output:[{content:[{type:'tool',text:'ignore'}]}]}),null);
 console.log('Synthetic provider checks passed');
}finally{global.fetch=original;console.warn=warn}

const {cleanKey,checkModel}=await import('./brain.mjs');
const env={OPENAI_API_KEY:' OPENAI_API_KEY="Bearer sk-test" '};
assert.equal(cleanKey(env.OPENAI_API_KEY),'sk-test');
assert.equal(cleanKey('sk-test\nother'),'');
assert.equal(await checkModel({OPENAI_API_KEY:'••••'}),'format_invalid');
try{
 for(const [status,outcome] of [[200,'model_read_ok'],[401,'invalid_api_key'],[403,'model_read_denied'],[500,'inconclusive']]){
   let request;
   global.fetch=async(url,opts)=>{
     request=[url,opts.headers.Authorization,opts.redirect,opts.body];
     return Response.json({error:{code:'invalid_api_key'}},{status});
   };
   assert.equal(await checkModel(env),outcome);
   assert.deepEqual(request,['https://api.openai.com/v1/models/gpt-4o-mini','Bearer sk-test','error',undefined]);
 }
}finally{global.fetch=original}

try{
 for(const [message,reason] of [['IP not authorized','ip_policy'],['account_deactivated','disabled'],['key revoked','expired_or_revoked'],['Incorrect API key provided','invalid_api_key'],['missing scopes','permissions'],['organization not found','project_access'],['missing bearer','missing_auth'],['unknown','unauthorized']]){
   global.fetch=async()=>Response.json({error:{message:message+' private fixture'}},{status:401});
   assert.equal(await checkModel(env),reason);
 }
}finally{global.fetch=original}

const {providerConfig}=await import('./provider-config.mjs');
const render={RENDER:'true',OPENAI_API_KEY:'sk-old',APPROVED_MODEL:'gpt-4o-mini'};
const selected=providerConfig(render,(path,encoding)=>{
 assert.equal(path,'/etc/secrets/Chutki_Beti');
 assert.equal(encoding,'utf8');
 return 'sk-proj-fixture\n';
});
assert.equal(selected.OPENAI_API_KEY,'sk-proj-fixture');
assert.equal(selected.source,'file');
assert.equal(render.OPENAI_API_KEY,'sk-old');
assert.equal(providerConfig(render,()=> 'bad value').OPENAI_API_KEY,undefined);
assert.equal(providerConfig(render,()=>{throw {code:'EACCES'}}).OPENAI_API_KEY,undefined);
assert.equal(providerConfig(render,()=>{throw {code:'ENOENT'}}).OPENAI_API_KEY,'sk-old');
assert.equal(providerConfig({...render,RENDER:'false'},()=>assert.fail()).OPENAI_API_KEY,'sk-old');
