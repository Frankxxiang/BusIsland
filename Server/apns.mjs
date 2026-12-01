import { readFileSync } from 'node:fs';
import { createPrivateKey, sign } from 'node:crypto';
import { connect } from 'node:http2';

export class ApplePush {
  constructor(env) {
    this.enabled = Boolean(env.APNS_KEY_PATH && env.APNS_KEY_ID && env.APNS_TEAM_ID && env.APP_BUNDLE_ID);
    if (!this.enabled) return;
    this.key = createPrivateKey(readFileSync(env.APNS_KEY_PATH));
    this.keyID = env.APNS_KEY_ID; this.teamID = env.APNS_TEAM_ID; this.bundleID = env.APP_BUNDLE_ID;
    this.origin = env.APNS_ENVIRONMENT === 'production' ? 'https://api.push.apple.com' : 'https://api.sandbox.push.apple.com';
  }
  authorization() {
    const now = Math.floor(Date.now() / 1000);
    if (this.jwt && now - this.issued < 3000) return this.jwt;
    const encode = obj => Buffer.from(JSON.stringify(obj)).toString('base64url');
    const body = `${encode({ alg: 'ES256', kid: this.keyID })}.${encode({ iss: this.teamID, iat: now })}`;
    const signature = sign('sha256', Buffer.from(body), { key: this.key, dsaEncoding: 'ieee-p1363' }).toString('base64url');
    this.jwt = `${body}.${signature}`; this.issued = now;
    return this.jwt;
  }
  async send(token, state, end = false) {
    if (!this.enabled) return { status: 503, reason: 'PushNotConfigured' };
    const now = Math.floor(Date.now() / 1000);
    const payload = JSON.stringify({ aps: { timestamp: now, event: end ? 'end' : 'update', 'content-state': state,
      'stale-date': Math.floor(state.validUntil), ...(end ? { 'dismissal-date': now } : {}) } });
    if (Buffer.byteLength(payload) > 4096) throw Error('Live Activity payload exceeds 4 KB');
    return new Promise((resolve, reject) => {
      const client = connect(this.origin);
      let settled = false;
      const finish = (error, result) => {
        if (settled) return; settled = true; client.close(); error ? reject(error) : resolve(result);
      };
      client.on('error', error => finish(error));
      client.setTimeout(12000, () => { client.destroy(); finish(Error('Apple push connection timed out')); });
      const request = client.request({ ':method': 'POST', ':path': `/3/device/${token}`,
        authorization: `bearer ${this.authorization()}`, 'apns-topic': `${this.bundleID}.push-type.liveactivity`,
        'apns-push-type': 'liveactivity', 'apns-priority': '5', 'apns-expiration': String(now + 90),
        'content-type': 'application/json' });
      let status = 0, response = '';
      request.on('response', headers => { status = Number(headers[':status']); });
      request.on('data', data => { response += data; });
      request.on('error', error => finish(error));
      request.on('end', () => {
        let reason;
        try { reason = JSON.parse(response).reason; } catch { /* 200 has no body. */ }
        finish(null, { status, reason });
      });
      request.end(payload);
    });
  }
}
