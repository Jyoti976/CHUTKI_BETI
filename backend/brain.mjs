// Text only. No tools, credentials from clients or conversation history.
export function createBrain({OPENAI_API_KEY,APPROVED_MODEL:model}){
 if(!OPENAI_API_KEY || model!=='gpt-4o-mini')return null;
 return async function reply(message,signal){
 const response=await fetch('https://api.openai.com/v1/responses',{
 redirect:'error',method:'POST',headers:{Authorization:'Bearer '+OPENAI_API_KEY,'Content-Type':'application/json'},
 body:JSON.stringify({model,store:false,max_output_tokens:320,
 instructions:'You are Chutki Beti, a respectful, warm daughter-like assistant. Reply briefly in the user language including Hindi, Odia, Bengali, Telugu, Tamil or English. Translate or draft when requested. You have no device tools. Never claim actions, execute transactions, request secrets or invent live app facts.',
 input:message}),signal});
 if(!response.ok)return null;
 return response.json();
 };
}
