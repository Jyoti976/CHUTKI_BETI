import postgres from './vendor/postgres/src/index.js';

export async function openLedger(url) {
  const sql=postgres(url,{max:3,connect_timeout:5,idle_timeout:20,
    onnotice:()=>{},connection:{statement_timeout:5000}});
  try {
    await sql`CREATE TABLE IF NOT EXISTS chutki_usage(
       period text PRIMARY KEY, n bigint NOT NULL CHECK(n>=0))`;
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
  return {reserve,cooldown,isRevoked, close:()=>sql.end({timeout:2})};
}
