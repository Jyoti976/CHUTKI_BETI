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
