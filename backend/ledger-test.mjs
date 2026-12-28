import assert from 'node:assert/strict';
import {openLedger} from './ledger.mjs';
const url='postgres://budget@127.0.0.1:54832/postgres';
const ledger=await openLedger(url);
try {
 if(process.argv.includes('--restart')){
   assert.equal(await ledger.isRevoked('revoked:synthetic'),true);
   assert.equal(await ledger.reserve('test',100,1),false);
   console.log('Restart preserved the limit');
 } else {
   assert.equal(await ledger.isRevoked('revoked:synthetic'),false);
   assert.equal(await ledger.reserve('revoked:synthetic',1),true);
   const sends=await Promise.all(Array.from({length:10},()=>ledger.cooldown('resend:test',1000)));
   assert.equal(sends.filter(Boolean).length,1);
   assert.equal(await ledger.cooldown('resend:test',60999),false);
   assert.equal(await ledger.cooldown('resend:test',61000),true);
   const rows=await Promise.all(Array.from({length:30},()=>ledger.reserve('test',100,10)));
   assert.equal(rows.filter(Boolean).length,10);
   assert.equal(await ledger.reserve('large',5,6),false);
   console.log('Concurrent cap passed');
 }
} finally {await ledger.close();}
