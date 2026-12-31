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
