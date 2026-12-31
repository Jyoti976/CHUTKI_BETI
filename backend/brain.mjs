// Text only. No tools, credentials from clients or conversation history.
export function createBrain({OPENAI_API_KEY,APPROVED_MODEL:model}){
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
