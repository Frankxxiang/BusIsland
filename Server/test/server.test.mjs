import test from 'node:test';
import assert from 'node:assert/strict';
import { mkdtemp, rm, readFile } from 'node:fs/promises';
import { tmpdir } from 'node:os';
import { join } from 'node:path';
import { createBusServer } from '../server.mjs';

test('private server authenticates, validates, persists, rotates tokens, and deletes sessions', async t => {
  const dir = await mkdtemp(join(tmpdir(), 'bus-island-test-'));
  const secret = 'a'.repeat(64);
  const fixture = await readFile(new URL('../../Tests/TransitCoreTests/Fixtures/trip_updates.pb', import.meta.url));
  const pushes = [];
  const app = await createBusServer({ BUS_ISLAND_ACCESS_TOKEN: secret, STATE_DIRECTORY: dir }, {
    noTimer: true, apple: { enabled: true, send: async (token, state) => { pushes.push({ token, state }); return { status: 200 }; } },
    fetch: async () => new Response(fixture)
  });
  await new Promise(resolve => app.server.listen(0, '127.0.0.1', resolve));
  t.after(async () => { await new Promise(resolve => app.server.close(resolve)); await app.persist(); await rm(dir, { recursive: true, force: true }); });
  const origin = `http://127.0.0.1:${app.server.address().port}`;
  const headers = { authorization: `Bearer ${secret}`, 'content-type': 'application/json' };
  assert.equal((await fetch(origin + '/v1/health')).status, 401);
  assert.equal((await fetch(origin + '/v1/health', { headers })).status, 200);
  const catalog = await (await fetch(origin + '/v1/catalog', { headers })).json();
  const r = catalog.routes[0];
  const body = { id: 'session-1', token: 'a'.repeat(64), tracks: [{ id: 'home', routeID: r.id, stopID: r.stopIDs[0], label: 'Home', directionID: null }] };
  const post = value => fetch(origin + '/v1/sessions', { method: 'POST', headers, body: JSON.stringify(value) });
  assert.equal((await post({ ...body, tracks: [{ ...body.tracks[0], stopID: 'missing' }] })).status, 400);
  const response = await post(body); assert.equal(response.status, 200);
  const first = await response.json();
  assert.equal(app.sessions.size, 1);
  await app.cycle();
  body.token = 'b'.repeat(64); assert.equal((await post(body)).status, 200);
  assert.equal(app.sessions.get(body.id).token, body.token);
  assert.equal(app.sessions.get(body.id).expiresAt, first.expiresAt, 'foreground refresh must not extend session indefinitely');
  assert.equal((await fetch(origin + '/v1/sessions/session-1', { method: 'DELETE', headers })).status, 200);
  assert.equal(app.sessions.size, 0);
  const persisted = JSON.parse(await readFile(join(dir, 'sessions.json'), 'utf8'));
  assert.deepEqual(persisted, []);
});

test('a retired token response cannot delete a newly rotated token', async t => {
  const dir = await mkdtemp(join(tmpdir(), 'bus-island-rotation-'));
  const fixture = await readFile(new URL('../../Tests/TransitCoreTests/Fixtures/trip_updates.pb', import.meta.url));
  let announce, complete;
  const reachedApple = new Promise(resolve => { announce = resolve; });
  const appleResponse = new Promise(resolve => { complete = resolve; });
  const app = await createBusServer({ BUS_ISLAND_ACCESS_TOKEN: 'a'.repeat(64), STATE_DIRECTORY: dir }, {
    noTimer: true, apple: { enabled: true, send: async () => { announce(); return appleResponse; } },
    fetch: async () => new Response(fixture)
  });
  t.after(async () => { await app.persist(); await rm(dir, { recursive: true, force: true }); });
  const c = JSON.parse(await readFile(new URL('../../Resources/catalog.json', import.meta.url)));
  const route = c.routes[0];
  const original = { id: 'rotation', token: 'a'.repeat(64), expiresAt: Date.now() / 1000 + 3600,
    tracks: [{ id: 'home', routeID: route.id, stopID: route.stopIDs[0], label: 'Home' }] };
  app.sessions.set(original.id, original);
  const cycle = app.cycle();
  await reachedApple;
  app.sessions.set(original.id, { ...original, token: 'b'.repeat(64) });
  complete({ status: 410, reason: 'Unregistered' });
  await cycle;
  assert.equal(app.sessions.get(original.id).token, 'b'.repeat(64));
});
