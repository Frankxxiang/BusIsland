import { createServer } from 'node:http';
import { readFile, writeFile, rename, mkdir } from 'node:fs/promises';
import { timingSafeEqual } from 'node:crypto';
import { fileURLToPath, pathToFileURL } from 'node:url';
import { dirname, resolve } from 'node:path';
import { ApplePush } from './apns.mjs';
import { decodeFeed, contentState, validateTracks } from './transit.mjs';

const here = dirname(fileURLToPath(import.meta.url));
const FEED = 'https://s3.amazonaws.com/etatransit.gtfs/catpublic.etaspot.net/trip_updates.pb';

export async function createBusServer(env = process.env, overrides = {}) {
  const accessToken = env.BUS_ISLAND_ACCESS_TOKEN;
  if (!accessToken || accessToken.length < 32) throw Error('Set BUS_ISLAND_ACCESS_TOKEN to a random secret of at least 32 characters.');
  const catalogPath = env.CATALOG_PATH || resolve(here, '../Resources/catalog.json');
  let catalog = JSON.parse(await readFile(catalogPath, 'utf8'));
  const stateDirectory = env.STATE_DIRECTORY || resolve(here, '.state');
  const statePath = resolve(stateDirectory, 'sessions.json');
  const apple = overrides.apple ?? new ApplePush(env);
  const sessions = new Map(); let feed; let cycling = false; let catalogReadAt = 0;
  let persistence = Promise.resolve();
  try {
    const restored = JSON.parse(await readFile(statePath, 'utf8'));
    for (const entry of restored) if (entry.expiresAt > Date.now() / 1000 && /^[A-Za-z0-9-]{1,80}$/.test(entry.id) && /^[a-f0-9]{32,512}$/i.test(entry.token)) {
      validateTracks(catalog, entry.tracks); sessions.set(entry.id, entry);
    }
  } catch (error) { if (error.code !== 'ENOENT') console.warn('Saved sessions could not be restored. Start tracking again in the app.'); }

  function persist() {
    const snapshot = JSON.stringify([...sessions.values()]);
    persistence = persistence.catch(() => {}).then(async () => {
      await mkdir(stateDirectory, { recursive: true, mode: 0o700 });
      const temporary = statePath + '.tmp';
      await writeFile(temporary, snapshot, { mode: 0o600 }); await rename(temporary, statePath);
    });
    return persistence;
  }

  async function cycle() {
    if (cycling) return;
    cycling = true;
    try {
      const now = Date.now() / 1000;
      if (now - catalogReadAt > 300) {
        try { catalog = JSON.parse(await readFile(catalogPath, 'utf8')); catalogReadAt = now; }
        catch { console.warn('Catalog refresh failed; keeping last valid timetable.'); }
      }
      if (sessions.size === 0) return; // Stay quiet and do not poll CAT with no active session.
      try {
        const response = await (overrides.fetch ?? fetch)(FEED, { signal: AbortSignal.timeout(15000), cache: 'no-store' });
        if (!response.ok) throw Error('CAT feed request failed');
        const data = await response.arrayBuffer();
        if (data.byteLength > 10_000_000) throw Error('CAT feed too large');
        feed = decodeFeed(data);
      } catch { console.warn('CAT live feed unavailable; old predictions will expire.'); }
      for (const session of [...sessions.values()]) {
        const ended = now >= session.expiresAt;
        if (!ended && now - (session.lastPushAt || 0) < 60) continue;
        try {
          const state = contentState(catalog, session.tracks, feed, now);
          const response = await apple.send(session.token, state, ended);
          // A token can rotate while an earlier APNs request is in flight.
          // An old token's 410 must never remove the replacement session.
          const current = sessions.get(session.id);
          if (!current || current.token !== session.token) continue;
          // Never log tokens or Apple credentials.
          if (ended || response.status === 410 || ['BadDeviceToken', 'Unregistered'].includes(response.reason)) sessions.delete(session.id);
          else if (response.status === 200) { current.lastPushAt = now; current.lastError = null; }
          else { current.lastError = response.reason || `APNs ${response.status}`; console.warn(`Apple push update failed: ${current.lastError}`); }
        } catch { console.warn('Apple push connection failed; will retry.'); }
      }
      await persist();
    } finally { cycling = false; }
  }

  function authorized(request) {
    const expected = Buffer.from(`Bearer ${accessToken}`), supplied = Buffer.from(request.headers.authorization || '');
    return supplied.length === expected.length && timingSafeEqual(supplied, expected);
  }
  async function bodyJSON(request) {
    if (!(request.headers['content-type'] || '').startsWith('application/json')) throw Error('Expected application/json');
    const chunks = []; let size = 0;
    for await (const chunk of request) { size += chunk.length; if (size > 16384) throw Error('Request too large'); chunks.push(chunk); }
    return JSON.parse(Buffer.concat(chunks).toString('utf8'));
  }
  function reply(response, status, value) {
    response.writeHead(status, { 'Content-Type': 'application/json', 'Cache-Control': 'no-store', 'X-Content-Type-Options': 'nosniff' });
    response.end(JSON.stringify(value));
  }
  const server = createServer(async (request, response) => {
    if (!authorized(request)) return reply(response, 401, { error: 'Unauthorized' });
    const path = request.url?.split('?')[0];
    try {
      if (request.method === 'GET' && path === '/v1/health') {
        return reply(response, 200, { ok: true, pushEnabled: apple.enabled, catalogVersion: catalog.version,
          sessions: sessions.size, pushErrors: [...sessions.values()].filter(s => s.lastError).length });
      }
      if (request.method === 'GET' && path === '/v1/catalog') return reply(response, 200, catalog);
      if (request.method === 'POST' && path === '/v1/sessions') {
        if (!apple.enabled) return reply(response, 503, { error: 'Configure Apple push credentials first' });
        const body = await bodyJSON(request);
        if (!body || !/^[A-Za-z0-9-]{1,80}$/.test(body.id) || typeof body.token !== 'string' || !/^[a-f0-9]{32,512}$/i.test(body.token)) throw Error('Invalid session');
        if (sessions.size >= 20 && !sessions.has(body.id)) return reply(response, 429, { error: 'Too many sessions' });
        const tracks = validateTracks(catalog, body.tracks);
        const old = sessions.get(body.id), now = Date.now() / 1000;
        sessions.set(body.id, { id: body.id, token: body.token, tracks, expiresAt: old?.expiresAt ?? now + 7200,
          lastPushAt: old?.lastPushAt ?? 0, lastError: old?.lastError ?? null });
        await persist();
        reply(response, 200, { ok: true, expiresAt: sessions.get(body.id).expiresAt });
        void cycle().catch(() => console.warn('Background update cycle failed; retrying on next interval.'));
        return;
      }
      if (request.method === 'DELETE' && /^\/v1\/sessions\/[A-Za-z0-9-]{1,80}$/.test(path)) {
        sessions.delete(path.split('/').at(-1)); await persist(); return reply(response, 200, { ok: true });
      }
      reply(response, 404, { error: 'Not found' });
    } catch { reply(response, 400, { error: 'Invalid request' }); }
  });
  server.requestTimeout = 20000; server.headersTimeout = 10000;
  server.on('clientError', (_, socket) => socket.end('HTTP/1.1 400 Bad Request\r\n\r\n'));
  const interval = overrides.noTimer ? null : setInterval(() => void cycle().catch(() => console.warn('Update cycle failed.')), 30000);
  interval?.unref();
  server.on('close', () => { if (interval) clearInterval(interval); });
  return { server, cycle, sessions, persist };
}

if (process.argv[1] && import.meta.url === pathToFileURL(resolve(process.argv[1])).href) {
  try {
    const { server } = await createBusServer();
    server.listen(Number(process.env.PORT || 8787), process.env.HOST || '127.0.0.1', () => console.log('Bus Island server is ready. Put an HTTPS reverse proxy in front for your iPhone.'));
  } catch (error) { console.error(error.message); process.exitCode = 1; }
}
