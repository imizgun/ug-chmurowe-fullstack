// Mocks must be declared before any imports — Jest hoists jest.mock() calls.

jest.mock('pg', () => {
  const mockQuery = jest.fn().mockImplementation((sql) => {
    const s = String(sql).toLowerCase();
    if (s.includes('count(*)'))     return Promise.resolve({ rows: [{ n: '3' }] });
    if (s.includes('select *'))     return Promise.resolve({ rows: [
      { id: 'a1', name: 'ABOBA 1', price: 10 },
      { id: 'a2', name: 'ABOBA 2', price: 25 },
      { id: 'a3', name: 'ABOBA 3', price: 5  },
    ]});
    if (s.includes('insert into'))  return Promise.resolve({ rows: [
      { id: 'new-id', name: 'Test item', price: 99 },
    ]});
    // SELECT 1, CREATE TABLE, etc.
    return Promise.resolve({ rows: [{ result: 1 }] });
  });

  return {
    Pool: jest.fn().mockImplementation(() => ({ query: mockQuery })),
  };
});

jest.mock('redis', () => {
  const mockClient = {
    on:      jest.fn(),
    connect: jest.fn().mockResolvedValue(undefined),
    ping:    jest.fn().mockResolvedValue('PONG'),
    get:     jest.fn().mockResolvedValue(null),   // always MISS by default
    set:     jest.fn().mockResolvedValue('OK'),
    del:     jest.fn().mockResolvedValue(1),
  };
  return { createClient: jest.fn().mockReturnValue(mockClient) };
});

const request = require('supertest');
const app     = require('./index');

// ── GET /health ───────────────────────────────────────────────────────────────
describe('GET /health', () => {
  it('responds with status 200', async () => {
    const res = await request(app).get('/health');
    expect(res.status).toBe(200);
  });

  it('returns status ok with postgres and redis fields', async () => {
    const res = await request(app).get('/health');
    expect(res.body.status).toBe('ok');
    expect(typeof res.body.uptime).toBe('number');
    expect(res.body.uptime).toBeGreaterThanOrEqual(0);
    expect(res.body.postgres).toBe('ok');
    expect(res.body.redis).toBe('ok');
  });
});

// ── GET /stats ────────────────────────────────────────────────────────────────
describe('GET /stats', () => {
  it('returns all required fields', async () => {
    const res = await request(app).get('/stats');
    expect(res.status).toBe(200);
    expect(typeof res.body.total).toBe('number');
    expect(typeof res.body.instance).toBe('string');
    expect(typeof res.body.uptime).toBe('number');
    expect(typeof res.body.serverTime).toBe('string');
    expect(typeof res.body.requestCount).toBe('number');
  });

  it('sets X-Cache header', async () => {
    const res = await request(app).get('/stats');
    expect(['HIT', 'MISS']).toContain(res.headers['x-cache']);
  });

  it('increments requestCount on each non-health request', async () => {
    const res1 = await request(app).get('/stats');
    const res2 = await request(app).get('/stats');
    expect(res2.body.requestCount).toBeGreaterThan(res1.body.requestCount);
  });
});
