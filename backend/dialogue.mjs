import {restricted} from './policy.mjs';

// Only a separately reviewed previous exchange. No tools, provider IDs or URLs.
export function conversation({message,previous}){
 const clean=s=>typeof s==='string'&&s.trim()&&s.length<=1500&&!restricted(s);
 if(!clean(message))throw Error('message');
 if(previous===undefined)return message;
 if(!Array.isArray(previous)||previous.length!==2||!previous.every(clean))throw Error('context');
 const input=[{role:'user',content:previous[0]},{role:'assistant',content:previous[1]},{role:'user',content:message}];
 if(Buffer.byteLength(JSON.stringify(input))>6000)throw Error('size');
 return input;
}
