import test from 'node:test';
import assert from 'node:assert/strict';
import { readFile } from 'node:fs/promises';
import { arrivals, decodeFeed, contentState, serviceBase, validateTracks, protobuf } from '../transit.mjs';

const now = Date.parse('2026-11-16T17:00:00Z') / 1000;
const track = { id: 'home', routeID: '7', stopID: 'b', label: 'Home', directionID: null, isPinned: true };
function catalog(seconds = 43800) {
  return { version: 'test', timezone: 'America/New_York',
    routes: [{ id: '7', shortName: '7', stopIDs: ['a', 'b'] }], stops: [{ id: 'b', name: 'Library' }],
    trips: [{ id: 't', routeID: '7', serviceID: 'weekday', directionID: 0, headsign: 'Downtown', stops: [
      { stopID: 'a', sequence: 1, arrival: seconds - 300, pickupAllowed: true },
      { stopID: 'b', sequence: 2, arrival: seconds, pickupAllowed: true }
    ] }], services: [{ id: 'weekday', start: '20260101', end: '20271231', weekdays: [2, 3, 4, 5, 6] }], exceptions: [] };
}
const stop = (delay, sequence = 2, relationship = 0) => ({ sequence, arrival: { delay }, relationship });
const feed = (stops = [], other = {}) => ({ timestamp: now, trips: [{ trip: { tripID: 't', relationship: 0 }, stops, ...other }] });
const next = f => arrivals(catalog(), track, f, now)[0];

test('fallback is marked scheduled', () => { assert.equal(next().isRealtime, false); assert.equal(next().time, now + 600); });
test('zero delay is a real live prediction', () => { assert.equal(next(feed([stop(0)])).isRealtime, true); });
test('negative delay is respected', () => { assert.equal(next(feed([stop(-120)])).time, now + 480); });
test('absolute time takes precedence', () => {
  const f = feed([{ sequence: 2, arrival: { time: now + 180, delay: 1000 }, relationship: 0 }]);
  assert.equal(next(f).time, now + 180);
});
test('delay propagates forward', () => { assert.equal(next(feed([stop(180, 1)])).time, now + 780); });
test('NO_DATA clears propagated delay', () => { assert.equal(next(feed([stop(180, 1), stop(undefined, 2, 2)])).isRealtime, false); });
test('skipped stops are omitted', () => { assert.equal(next(feed([stop(undefined, 2, 1)])), undefined); });
test('cancellations are omitted', () => { assert.equal(next(feed([], { trip: { tripID: 't', relationship: 3 } })), undefined); });
test('other-day cancellation does not hide today', () => {
  assert.ok(next(feed([], { trip: { tripID: 't', relationship: 3, startDate: '20261117' } })));
});
test('stale feed and stale per-trip timestamp lose live status', () => {
  const f = feed([stop(180)]); f.timestamp -= 121; assert.equal(next(f).isRealtime, false);
  assert.equal(next(feed([stop(180)], { timestamp: now - 300 })).isRealtime, false);
});
test('holiday removes a scheduled service', () => {
  const c = catalog(); c.exceptions = [{ serviceID: 'weekday', date: '20261116', added: false }];
  assert.equal(arrivals(c, track, undefined, now).length, 0);
});
test('direction is filtered', () => { assert.equal(arrivals(catalog(), { ...track, directionID: 1 }, undefined, now).length, 0); });
test('24-hour stop times belong to previous service date', () => {
  const t = Date.parse('2026-11-17T05:05:00Z') / 1000;
  assert.equal(arrivals(catalog(87000), track, undefined, t)[0].time, t + 300);
});
test('DST uses GTFS noon-minus-twelve-hours base', () => {
  assert.equal(serviceBase('20260308', 'America/New_York'), Date.parse('2026-03-08T04:00:00Z') / 1000);
});
test('payload uses plain epoch numbers and stays under 4KB', () => {
  const state = contentState(catalog(), [track], feed([stop(0)]), now);
  assert.equal(state.entries[0].arrivalEpoch, now + 600);
  assert.equal(state.entries[0].isRealtime, true);
  assert.equal(state.validUntil, now + 120);
  assert.ok(Buffer.byteLength(JSON.stringify({ aps: { 'content-state': state } })) < 4096);
});
test('validation rejects unrelated stops, duplicate IDs, null, and too many tracks', () => {
  assert.throws(() => validateTracks(catalog(), [{ ...track, stopID: 'wrong' }]));
  assert.throws(() => validateTracks(catalog(), [track, track]));
  assert.throws(() => validateTracks(catalog(), [null]));
  assert.throws(() => validateTracks(catalog(), [track, track, track]));
});
test('real CAT feeds decode and join to the current catalog', async () => {
  const c = JSON.parse(await readFile(new URL('../../Resources/catalog.json', import.meta.url)));
  const data = await readFile(new URL('../../Tests/TransitCoreTests/Fixtures/trip_updates.pb', import.meta.url));
  const f = decodeFeed(data); assert.ok(f.trips.length > 0);
  let count = 0;
  for (const u of f.trips) {
    const t = c.trips.find(t => t.id === u.trip.tripID); if (!t) continue;
    for (const s of t.stops) {
      const a = arrivals(c, { ...track, routeID: t.routeID, stopID: s.stopID }, f, f.timestamp, 10);
      if (a.some(a => a.isRealtime)) count++;
    }
  }
  assert.ok(count > 0, 'CAT delay-only updates must become usable arrivals');
  const positions = decodeFeed(await readFile(new URL('../../Tests/TransitCoreTests/Fixtures/position_updates.pb', import.meta.url)));
  assert.ok(positions.vehicles.length > 0);
});
test('malformed and oversized varints are rejected', () => {
  assert.throws(() => decodeFeed(Buffer.from([0x0a, 0xff])));
  assert.throws(() => protobuf(Buffer.alloc(12, 0xff)));
  assert.throws(() => protobuf(Buffer.from([0])));
});
