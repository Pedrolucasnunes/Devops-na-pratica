'use strict';

const request = require('supertest');
const { createApp } = require('../src/app');

describe('Observabilidade e segurança', () => {
  let app;
  beforeEach(() => {
    app = createApp();
  });

  test('GET /metrics expõe métricas no formato Prometheus', async () => {
    await request(app).post('/tasks').send({ title: 'Monitorar API' });
    await request(app).get('/tasks/1');
    const res = await request(app).get('/metrics');
    expect(res.status).toBe(200);
    expect(res.headers['content-type']).toMatch(/text\/plain/);
    expect(res.text).toMatch(/http_requests_total\{.*route="\/tasks\/:id".*\} 1/);
    expect(res.text).toMatch(/http_request_duration_seconds_bucket/);
    expect(res.text).toMatch(/taskflow_tasks\{service="taskflow-api"\} 1/);
  });

  test('rota inexistente é contabilizada sem explodir cardinalidade', async () => {
    await request(app).get('/qualquer/coisa/123');
    const res = await request(app).get('/metrics');
    expect(res.text).toMatch(/route="nao_encontrada"/);
    expect(res.text).not.toMatch(/qualquer\/coisa/);
  });

  test('responde com cabeçalhos de segurança do helmet', async () => {
    const res = await request(app).get('/health');
    expect(res.headers['x-content-type-options']).toBe('nosniff');
    expect(res.headers['x-frame-options']).toBeDefined();
    expect(res.headers['x-powered-by']).toBeUndefined();
  });

  test('/health informa versão e ambiente vindos das variáveis', async () => {
    process.env.APP_VERSION = '9.9.9';
    process.env.APP_ENV = 'staging';
    const res = await request(app).get('/health');
    expect(res.body).toMatchObject({ status: 'ok', version: '9.9.9', env: 'staging' });
    delete process.env.APP_VERSION;
    delete process.env.APP_ENV;
  });

  test('JSON malformado retorna 400 e não 500', async () => {
    const res = await request(app)
      .post('/tasks')
      .set('Content-Type', 'application/json')
      .send('{"title": ');
    expect(res.status).toBe(400);
    expect(res.body.error).toBe('JSON inválido');
  });

  test('payload acima de 10kb retorna 413', async () => {
    const res = await request(app).post('/tasks').send({ title: 'x'.repeat(20000) });
    expect(res.status).toBe(413);
  });
});
