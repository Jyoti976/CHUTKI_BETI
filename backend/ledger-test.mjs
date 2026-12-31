import {limit,requestCeiling} from './budget.mjs';
import assert from 'node:assert/strict';
import {openLedger} from './ledger.mjs';
const url='postgres://budget@127.0.0.1:54832/postgres';
const ledger=await openLedger(url);
const maxSpend=limit(10,1000000), price=requestCeiling(150000,600000);
try {
 if(process.argv.includes('--restart')){
   assert.equal(await ledger.isRevoked('revoked:synthetic'),true);
   assert.equal(await ledger.reserve('test',100,1),false);
   assert.equal(await ledger.reserve('cost:synthetic',maxSpend,price),false);
   console.log('Restart preserved the limit');
 } else {
   assert.equal(await ledger.isRevoked('revoked:synthetic'),false);
   assert.equal(await ledger.reserve('revoked:synthetic',1),true);
   const costs=await Promise.all(Array.from({length:80},()=>ledger.reserve('cost:synthetic',maxSpend,price)));
   assert.equal(costs.filter(Boolean).length,56);
   assert.equal(maxSpend,80000);
   console.log('INR 10 cap: 56 of 80 concurrent reservations accepted, 24 denied');
   const sends=await Promise.all(Array.from({length:10},()=>ledger.cooldown('resend:test',1000)));
   assert.equal(sends.filter(Boolean).length,1);
   assert.equal(await ledger.cooldown('resend:test',60999),false);
   assert.equal(await ledger.cooldown('resend:test',61000),true);
   const rows=await Promise.all(Array.from({length:30},()=>ledger.reserve('test',100,10)));
   assert.equal(rows.filter(Boolean).length,10);
   assert.equal(await ledger.reserve('large',5,6),false);
   const {issue,lookup,consume}=ledger.challenges;
   await issue('a','d',1000);
   assert.equal(await lookup('a','other'),undefined);
   await issue('a','d',62000);
   assert.equal(await lookup('a','d'),62000);
   assert.equal(await consume('a','d',1000),false);
   const checks=await Promise.all(Array.from({length:10},()=>consume('a','d',62000)));
   assert.equal(checks.filter(Boolean).length,1);
   console.log('Concurrent cap and OTP consumption passed');
 }
} finally {await ledger.close();}
