const { createClient } = require('redis');
const { Pool } = require('pg');
const fs = require('fs');

const QUEUE = 'tasks';
const POLL_MS = 2000;

function readSecret(name) {
  try { return fs.readFileSync(`/run/secrets/${name}`, 'utf8').trim(); }
  catch { return null; }
}

const dbUser     = readSecret('db_user')     || 'worker';
const dbPassword = readSecret('db_password') || 'worker123';
const dbHost     = process.env.POSTGRES_HOST || 'postgres';
const dbName     = process.env.POSTGRES_DB   || 'products';

const redis = createClient({ url: process.env.REDIS_URL || 'redis://redis:6379' });
redis.on('error', err => console.error('[redis]', err.message));

const pg = new Pool({
  connectionString: process.env.DATABASE_URL ||
    `postgresql://${dbUser}:${dbPassword}@${dbHost}:5432/${dbName}`,
});

async function ensureSchema() {
  await pg.query(`
    CREATE TABLE IF NOT EXISTS task_results (
      id          SERIAL PRIMARY KEY,
      task        TEXT    NOT NULL,
      result      TEXT    NOT NULL,
      processed_at TIMESTAMPTZ DEFAULT NOW()
    )
  `);
}

async function processTask(raw) {
  let task;
  try { task = JSON.parse(raw); } catch { task = { payload: raw }; }
  const result = `processed: ${JSON.stringify(task)}`;
  await pg.query(
    'INSERT INTO task_results(task, result) VALUES($1, $2)',
    [JSON.stringify(task), result]
  );
  console.log(`[worker] done — ${result}`);
}

async function loop() {
  await redis.connect();
  console.log('[worker] redis connected');
  await ensureSchema();
  console.log('[worker] pg schema ready');

  console.log(`[worker] polling queue "${QUEUE}" every ${POLL_MS}ms`);
  while (true) {
    try {
      const item = await redis.brPop(QUEUE, POLL_MS / 1000);
      if (item) await processTask(item.element);
    } catch (err) {
      console.error('[worker] error:', err.message);
      await new Promise(r => setTimeout(r, POLL_MS));
    }
  }
}

loop().catch(err => { console.error(err); process.exit(1); });
