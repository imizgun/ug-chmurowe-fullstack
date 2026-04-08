const request = require('supertest');
const app = require('./index');

describe('GET /health', () => {
  it('responds with status 200', async () => {
    const res = await request(app).get('/health');
    expect(res.status).toBe(200);
  });

  it('returns status ok and numeric uptime', async () => {
    const res = await request(app).get('/health');
    expect(res.body.status).toBe('ok');
    expect(typeof res.body.uptime).toBe('number');
    expect(res.body.uptime).toBeGreaterThanOrEqual(0);
  });
});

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

  it('increments requestCount on each non-health request', async () => {
    const res1 = await request(app).get('/stats');
    const res2 = await request(app).get('/stats');
    expect(res2.body.requestCount).toBeGreaterThan(res1.body.requestCount);
  });
});
