const express = require('express');
const cors = require('cors');
const { v4: uuidv4 } = require('uuid');
const { Pool } = require('pg');
const { createClient } = require('redis');
const fs = require('fs');
const path = require('path');

const app         = express();
const PORT        = parseInt(process.env.BACKEND_PORT || process.env.PORT || '3000', 10);
const INSTANCE_ID = process.env.INSTANCE_ID || process.env.HOSTNAME || uuidv4();
const STATS_TTL   = parseInt(process.env.STATS_TTL || '10', 10);
const LOG_DIR     = process.env.LOG_DIR || '/app/logs';
const startTime   = Date.now();
let requestCount  = 0;

// ── PostgreSQL ────────────────────────────────────────────────────────────────
function readSecret(name) {
  try { return fs.readFileSync(`/run/secrets/${name}`, 'utf8').trim(); }
  catch { return null; }
}

const dbUser     = readSecret('db_user')     || 'product';
const dbPassword = readSecret('db_password') || 'product123';
const dbHost     = process.env.POSTGRES_HOST || 'postgres';
const dbName     = process.env.POSTGRES_DB   || 'products';

const pgPool = new Pool({
  connectionString: process.env.DATABASE_URL ||
    `postgresql://${dbUser}:${dbPassword}@${dbHost}:5432/${dbName}`,
});

async function ensureSchema() {
  await pgPool.query(`
    CREATE TABLE IF NOT EXISTS items (
      id  TEXT PRIMARY KEY,
      name TEXT NOT NULL,
      price NUMERIC NOT NULL
    )
  `);
  const { rows } = await pgPool.query('SELECT COUNT(*) AS n FROM items');
  if (rows[0].n === '0') {
    const seed = [
      [uuidv4(), 'ABOBA 1', 10],
      [uuidv4(), 'ABOBA 2', 25],
      [uuidv4(), 'ABOBA 3', 5],
    ];
    for (const [id, name, price] of seed) {
      await pgPool.query(
        'INSERT INTO items(id, name, price) VALUES($1, $2, $3)',
        [id, name, price]
      );
    }
    console.log('[pg] seeded initial items');
  }
}

const redisClient = createClient({
  url: process.env.REDIS_URL || 'redis://redis:6379',
});
redisClient.on('error', err => console.error('[redis]', err.message));

let _redisReady = false;

async function redis() {
  if (!_redisReady) {
    await redisClient.connect();
    _redisReady = true;
  }
  return redisClient;
}

function appendLog(filename, line) {
  try {
    fs.mkdirSync(LOG_DIR, { recursive: true });
    fs.appendFileSync(path.join(LOG_DIR, filename), line + '\n');
  } catch { }
}

app.use(cors());
app.use(express.json());
app.use((req, res, next) => {
  if (req.path !== '/health') {
    requestCount++;
    appendLog('access.log',
      `[${new Date().toISOString()}] ${req.method} ${req.path}`);
  }
  next();
});

app.get('/health', async (req, res) => {
  const result = {
    status:   'ok',
    uptime:   Math.floor((Date.now() - startTime) / 1000),
    postgres: 'ok',
    redis:    'ok',
  };

  try {
    await pgPool.query('SELECT 1');
  } catch (e) {
    result.postgres = `error: ${e.message}`;
    result.status   = 'degraded';
  }

  try {
    const r = await redis();
    await r.ping();
  } catch (e) {
    result.redis  = `error: ${e.message}`;
    result.status = 'degraded';
  }

  res.json(result);
});

app.get('/items', async (req, res) => {
  try {
    const { rows } = await pgPool.query(
      'SELECT * FROM items ORDER BY name'
    );
    res.json(rows);
  } catch (e) {
    res.status(503).json({ error: 'database unavailable', detail: e.message });
  }
});

app.post('/items', async (req, res) => {
  const { name, price } = req.body;
  if (!name || price === undefined) {
    return res.status(400).json({ error: 'name and price are required' });
  }
  try {
    const { rows } = await pgPool.query(
      'INSERT INTO items(id, name, price) VALUES($1, $2, $3) RETURNING *',
      [uuidv4(), name, Number(price)]
    );
    
    try { const r = await redis(); await r.del('stats'); } catch { /* ok */ }
    res.status(201).json(rows[0]);
  } catch (e) {
    res.status(503).json({ error: 'database unavailable', detail: e.message });
  }
});

app.get('/stats', async (req, res) => {
  try {
    const r = await redis();
    const cached = await r.get('stats');
    if (cached) {
      res.set('X-Cache', 'HIT');
      return res.json(JSON.parse(cached));
    }
  } catch {  }

  
  try {
    const { rows } = await pgPool.query(
      'SELECT COUNT(*) AS n FROM items'
    );
    const data = {
      total:        parseInt(rows[0].n, 10),
      instance:     INSTANCE_ID,
      uptime:       Math.floor((Date.now() - startTime) / 1000),
      serverTime:   new Date().toISOString(),
      requestCount,
    };

    try {
      const r = await redis();
      await r.set('stats', JSON.stringify(data), { EX: STATS_TTL });
    } catch {  }

    res.set('X-Cache', 'MISS');
    res.json(data);
  } catch (e) {
    res.status(503).json({ error: 'database unavailable', detail: e.message });
  }
});

if (require.main === module) {
  (async () => {
    try {
      await redis();
      console.log('[redis] connected');
    } catch (e) {
      console.warn('[redis] connect failed:', e.message);
    }
    try {
      await ensureSchema();
      console.log('[pg] schema ready');
    } catch (e) {
      console.warn('[pg] schema init failed:', e.message);
    }
    appendLog('app.log',
      `[${new Date().toISOString()}] started instance=${INSTANCE_ID} port=${PORT}`);
    app.listen(PORT, () =>
      console.log(`Backend running on port ${PORT}, instance: ${INSTANCE_ID}`)
    );
  })();
}

module.exports = app;
