import http from 'node:http';
if((process.env.OPENAI_API_KEY || process.env.AUTH_URL) && process.env.DURABLE_BUDGET === 'yes' &&
    (process.env.DATABASE_URL || (!process.env.RENDER && process.env.DB_PATH))){
  await import('./server.mjs');
  if(process.env.RENDER==='true' && process.env.OPENAI_API_KEY){
    const {checkModel}=await import('./brain.mjs');
    checkModel(process.env).then(status=>console.info('model_probe',status));
  }
} else {
  // No upstream connection or user data processing without protected settings.
  http.createServer((req,res)=>{
    const health=req.method==='GET' && req.url==='/health';
    res.writeHead(health?200:503,{'Cache-Control':'no-store','Content-Type':'application/json'});
    res.end(JSON.stringify(health?{service:'chutki-beti',chat:false}:{error:'offline'}));
  }).listen(Number(process.env.PORT),process.env.TRUST_TLS_PROXY==='yes'?'0.0.0.0':'127.0.0.1');
}
