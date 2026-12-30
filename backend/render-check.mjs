// Read-only release check. No auth request, mail or model use.
import assert from 'node:assert/strict';
const response=await fetch('https://chutki-beti-976.onrender.com/health',{
 redirect:'error',signal:AbortSignal.timeout(90000)
});
assert.equal(response.status,200);
const status=await response.json();
assert.equal(status.service,'chutki-beti');
assert.equal(status.protocol,2,'Expected the protocol 2 backend');
assert.equal(status.emailConfigured,true,'Email configuration not ready');
assert.equal(status.chat,true,'Chat configuration not ready');
console.log('Protocol and configuration flags verified. Provider delivery still requires an authorized client test.');
