// Conservative accounting assumption, not a live FX quote.
export function limit(inr, microUsd) {
  if (![inr, microUsd].every(v => Number.isSafeInteger(v) && v > 0 && v <= 1e9)) {
    throw Error('Invalid daily limits');
  }
  return Math.min(microUsd, Math.min(10,inr) * 8000); // INR 125 per USD
}

// Indian Standard Time is UTC+05:30 throughout the year.
export function indiaTime(ms = Date.now()) {
  return new Date(ms + 330 * 60000).toISOString().slice(0,16);
}

// GPT-4o mini standard text, uncached, micro-USD per million tokens.
// Reserve the bounded input (including instructions) and full output before fetch.
// A lower environment value cannot silently reduce the approved price floor.
export function requestCeiling(inputRate,outputRate){
  if(![inputRate,outputRate].every(v=>Number.isSafeInteger(v)&&v>0&&v<=1e9))
    throw Error('Invalid model rates');
  return Math.ceil((8192*Math.max(inputRate,150000)+320*Math.max(outputRate,600000))/1e6);
}

// Retain full reservations on ambiguous responses. Never refund on timeout.
export function charge(usage,inputRate,outputRate){
 const i=usage?.input_tokens,o=usage?.output_tokens;
 if(!Number.isSafeInteger(i)||i<=0||i>8192||!Number.isSafeInteger(o)||o<0||o>320)return null;
 return Math.ceil((i*Math.max(inputRate,150000)+o*Math.max(outputRate,600000))/1e6);
}

// The shared cap remains in force across accounts, including older installations.
export function meter(store,account,day,total,ceiling){
 const keys=['cost:'+day,'usercost:'+day+':'+account];
 return {
   async remaining(){
     const spent=await store.spent(keys);
     const left=Math.max(0,total-spent);
     return {day,remainingPaise:Math.floor(left/80),canReserve:left>=ceiling};
   },
   async reserve(){
     if(!await store.hold(keys,total,ceiling))return null;
     let used=false;
     return async amount=>{
       if(used||!Number.isSafeInteger(amount)||amount<1||amount>ceiling)return false;
       used=true;
       if(amount<ceiling)await store.refund(keys,ceiling-amount);
       return true;
     };
   }
 };
}

export function sqliteMeter(db){
 const get=db.prepare('SELECT n FROM usage WHERE period=?');
 const add=db.prepare('INSERT INTO usage VALUES(?,?) ON CONFLICT(period) DO UPDATE SET n=n+excluded.n');
 const change=db.prepare('UPDATE usage SET n=n-? WHERE period=? AND n>=?');
 const spent=keys=>Math.max(...keys.map(k=>get.get(k)?.n??0));
 function tx(fn){
   db.exec('BEGIN IMMEDIATE');
   try{const value=fn();db.exec('COMMIT');return value;}
   catch(e){db.exec('ROLLBACK');throw e;}
 }
 return {spent,
   hold:(keys,max,n)=>tx(()=>{
     if(spent(keys)+n>max)return false;
     for(const k of keys)add.run(k,n);
     return true;
   }),
   refund:(keys,n)=>tx(()=>{
     for(const k of keys)if(!change.run(n,k,n).changes)throw Error('reservation');
   })
 };
}
