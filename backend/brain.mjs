// Text only. No tools, credentials from clients or conversation history.
export function createBrain({OPENAI_API_KEY,APPROVED_MODEL:model}){
 OPENAI_API_KEY=cleanKey(OPENAI_API_KEY);
 if(!OPENAI_API_KEY || model!=='gpt-4o-mini')return null;
 return async function reply(message,signal){
 const response=await fetch('https://api.openai.com/v1/responses',{
 redirect:'error',method:'POST',headers:{Authorization:'Bearer '+OPENAI_API_KEY,'Content-Type':'application/json'},
 body:JSON.stringify({model,store:false,max_output_tokens:320,
 instructions:'You are Chutki Beti, a respectful, warm daughter-like assistant. Reply briefly in the user language including Hindi, Odia, Bengali, Telugu, Tamil or English. Translate or draft when requested. You have no device tools. Never claim actions, execute transactions, request secrets or invent live app facts.',
 input:message}),signal});
 if(!response.ok){
   const code=await response.json().then(data=>data?.error?.code,()=>null);
   const reason=providerFailure(response.status,code);
   console.warn('chat_provider',response.status,reason);
   return null;
 }
 return response.json();
 };
}

// Only fixed categories leave the parser. Provider errors can include private input.
export function providerFailure(status,code){
 if(status===401)return 'credentials';
 if(status===403)return 'access';
 if(code==='model_not_found')return 'model';
 if(status===429)return code==='insufficient_quota'?'quota':'rate';
 if(status>=500)return 'upstream';
 return 'rejected';
}

export function readAnswer(data){
 if(!Array.isArray(data?.output))return null;
 for(const part of data.output){
   if(!Array.isArray(part?.content))continue;
   for(const item of part.content){
     if(item?.type!=='output_text' && item?.type!=='refusal')continue;
     const text=item.type==='refusal'?item.refusal:item.text;
     if(typeof text==='string' && text.trim())return text.trim();
   }
 }
 return null;
}

// Only remove unambiguous copy/paste wrappers. Never guess missing key bytes.
export function cleanKey(raw){
 if(typeof raw!=='string')return '';
 const key=raw.trim().replace(/^OPENAI_API_KEY\s*=\s*/,'')
   .replace(/^(["'])(.*)\1$/,'$2').trim().replace(/^Bearer[ \t]+/i,'').trim();
 return /^[!-~]+$/.test(key)?key:'';
}

// Render-only read of public model metadata. No prompts, retries or generations.
export async function checkModel(env){
 const key=cleanKey(env.OPENAI_API_KEY);
 if(!key || !/^sk-[A-Za-z0-9_-]+$/.test(key))return 'format_invalid';
 try{
   const res=await fetch('https://api.openai.com/v1/models/gpt-4o-mini',{
     redirect:'error',signal:AbortSignal.timeout(8000),headers:{Authorization:'Bearer '+key}});
   if(res.status===200)return 'model_read_ok';
   if(res.status===401){
     const code=await res.json().then(r=>r?.error?.code,()=>null);
     return code==='invalid_api_key'?'invalid_api_key':'unauthorized';
   }
   return res.status===403?'model_read_denied':'inconclusive';
 }catch{return 'inconclusive'}
}
