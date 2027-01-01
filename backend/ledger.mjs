import postgres from './vendor/postgres/src/index.js';

export async function openLedger(url) {
  const sql=postgres(url,{max:3,connect_timeout:5,idle_timeout:20,
    onnotice:()=>{},connection:{statement_timeout:5000}});
  try {
    await sql`CREATE TABLE IF NOT EXISTS chutki_usage(
       period text PRIMARY KEY, n bigint NOT NULL CHECK(n>=0))`;
    await sql`CREATE TABLE IF NOT EXISTS chutki_otp_window(
       account text PRIMARY KEY, device text NOT NULL, issued bigint NOT NULL)`;
  } catch {
    await sql.end({timeout:1});
    throw Error('Budget database unavailable');
  }
  async function reserve(period,max,amount=1) {
    if (amount>max) return false;
    const rows=await sql`INSERT INTO chutki_usage(period,n)
      VALUES(${period},${amount})
      ON CONFLICT(period) DO UPDATE SET n=chutki_usage.n+excluded.n
      WHERE chutki_usage.n+excluded.n <= ${max}
      RETURNING n`;
    return rows.length===1;
  }
  async function cooldown(period,now) {
    const rows=await sql`INSERT INTO chutki_usage(period,n) VALUES(${period},${now})
      ON CONFLICT(period) DO UPDATE SET n=excluded.n
      WHERE chutki_usage.n+60000 <= excluded.n RETURNING n`;
    return rows.length===1;
  }
  async function isRevoked(key) {
    const rows=await sql`SELECT 1 FROM chutki_usage WHERE period=${key} AND n>0`;
    return rows.length!==0;
  }
  const challenges={
    async issue(account,device,issued){
      await sql`INSERT INTO chutki_otp_window(account,device,issued)
        VALUES(${account},${device},${issued}) ON CONFLICT(account)
        DO UPDATE SET device=excluded.device,issued=excluded.issued`;
    },
    async lookup(account,device){
      const rows=await sql`SELECT issued FROM chutki_otp_window
        WHERE account=${account} AND device=${device}`;
      return rows.length ? Number(rows[0].issued) : undefined;
    },
    async consume(account,device,issued){
      const rows=await sql`DELETE FROM chutki_otp_window WHERE account=${account}
        AND device=${device} AND issued=${issued} RETURNING issued`;
      return rows.length===1;
    }
  };
  const accounting={
    async spent(keys){
      const [row]=await sql`SELECT COALESCE(MAX(n),0) AS n FROM chutki_usage WHERE period IN ${sql(keys)}`;
      return Number(row.n);
    },
    async hold(keys,max,n){
      if(n>max)return false;
      const denied=new Error('limit');
      try{
        return await sql.begin(async tx=>{
          for(const key of keys){
            const rows=await tx`INSERT INTO chutki_usage VALUES(${key},${n})
              ON CONFLICT(period) DO UPDATE SET n=chutki_usage.n+excluded.n
              WHERE chutki_usage.n+excluded.n<=${max} RETURNING n`;
            if(!rows.length)throw denied;
          }
          return true;
        });
      }catch(e){if(e===denied)return false;throw e;}
    },
    refund:(keys,n)=>sql.begin(async tx=>{
      for(const key of keys){
        const rows=await tx`UPDATE chutki_usage SET n=n-${n} WHERE period=${key} AND n>=${n} RETURNING n`;
        if(!rows.length)throw Error('reservation');
      }
    })
  };
  return {accounting,reserve,cooldown,isRevoked,challenges, close:()=>sql.end({timeout:2})};
}
