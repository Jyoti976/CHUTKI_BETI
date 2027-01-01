// Optional reviewed text exchange only. No tools or credentials from clients.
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
     return authReason(await res.json().then(r=>r?.error,()=>null));
   }
   return res.status===403?'model_read_denied':'inconclusive';
 }catch{return 'inconclusive'}
}

// Never return raw provider text, which can contain part of a credential.
function authReason(error){
 const detail=[error?.code,error?.type,error?.message]
   .filter(x=>typeof x==='string').join(' ').toLowerCase().replaceAll('_',' ');
 if(/ip (address|not authorized|allowlist)|ip-based/.test(detail))return 'ip_policy';
 if(/deactivated|disabled|suspended|archived/.test(detail))return 'disabled';
 if(/revoked|expired/.test(detail))return 'expired_or_revoked';
 if(/invalid api key|incorrect api key|invalid authentication token/.test(detail))return 'invalid_api_key';
 if(/missing scopes|insufficient permissions/.test(detail))return 'permissions';
 if(/organization|organisation|project/.test(detail))return 'project_access';
 if(/missing.*(bearer|key)|didn't provide an api key/.test(detail))return 'missing_auth';
 return 'unauthorized';
}
