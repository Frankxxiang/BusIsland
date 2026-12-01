// GTFS-RT wire decoding and timetable joins. No third-party dependencies.
export function protobuf(data) {
  const b = Buffer.from(data); let offset = 0; const fields = new Map();
  function varint() {
    let value = 0n;
    for (let shift = 0n; shift <= 63n; shift += 7n) {
      if (offset >= b.length) throw Error('Truncated protobuf');
      const byte = b[offset++];
      if (shift === 63n && byte > 1) throw Error('Invalid varint');
      value |= BigInt(byte & 127) << shift;
      if (!(byte & 128)) return value;
    }
    throw Error('Invalid varint');
  }
  while (offset < b.length) {
    const key = varint(); const field = Number(key >> 3n); const type = Number(key & 7n); let value;
    if (field < 1 || field > 536870911) throw Error('Invalid protobuf field');
    if (type === 0) value = varint();
    else if (type === 2) {
      const size = Number(varint());
      if (!Number.isSafeInteger(size) || size > b.length - offset) throw Error('Invalid protobuf length');
      value = b.subarray(offset, offset + size); offset += size;
    } else if (type === 5) {
      if (offset + 4 > b.length) throw Error('Truncated float');
      value = b.readFloatLE(offset); offset += 4;
    } else if (type === 1) {
      if (offset + 8 > b.length) throw Error('Truncated double');
      value = b.readDoubleLE(offset); offset += 8;
    } else throw Error('Unsupported protobuf wire type');
    if (!fields.has(field)) fields.set(field, []);
    fields.get(field).push(value);
  }
  return fields;
}
const one = (p, n) => p.get(n)?.at(-1);
const number = (p, n) => one(p, n) === undefined ? undefined : Number(one(p, n));
const signed = (p, n) => one(p, n) === undefined ? undefined : Number(BigInt.asIntN(32, one(p, n)));
const string = (p, n) => one(p, n)?.toString('utf8');
const msg = (p, n) => one(p, n) === undefined ? undefined : protobuf(one(p, n));
const messages = (p, n) => (p.get(n) ?? []).map(protobuf);
const descriptor = p => ({ tripID: string(p, 1) ?? '', routeID: string(p, 5), startDate: string(p, 3), relationship: number(p, 4) ?? 0 });
const event = p => p && ({ time: number(p, 2), delay: signed(p, 1) });

export function decodeFeed(data) {
  const root = protobuf(data), header = msg(root, 1);
  if (!header || !['1.0', '2.0'].includes(string(header, 1)) || number(header, 3) === undefined) throw Error('Invalid GTFS-RT header');
  if ((number(header, 2) ?? 0) !== 0) throw Error('Differential feeds are unsupported');
  const feed = { timestamp: number(header, 3), trips: [], vehicles: [] };
  for (const entity of messages(root, 2)) {
    if (number(entity, 2) === 1) continue;
    const update = msg(entity, 3), vehicle = msg(entity, 4);
    if (update && msg(update, 1)) feed.trips.push({
      trip: descriptor(msg(update, 1)), timestamp: number(update, 4), delay: signed(update, 5),
      stops: messages(update, 2).map(p => ({ sequence: number(p, 1), stopID: string(p, 4),
        arrival: event(msg(p, 2)), departure: event(msg(p, 3)), relationship: number(p, 5) ?? 0 }))
    });
    const position = vehicle && msg(vehicle, 2);
    if (position) {
      const latitude = number(position, 1), longitude = number(position, 2);
      if (!Number.isFinite(latitude) || !Number.isFinite(longitude) || Math.abs(latitude) > 90 || Math.abs(longitude) > 180) continue;
      feed.vehicles.push({ id: string(msg(vehicle, 8) ?? new Map(), 1) ?? string(entity, 1),
        tripID: string(msg(vehicle, 1) ?? new Map(), 1) ?? '', latitude, longitude,
        timestamp: number(vehicle, 5) ?? feed.timestamp });
    }
  }
  return feed;
}

export const isFresh = (timestamp, now) => Number.isFinite(timestamp) && now - timestamp >= -60 && now - timestamp <= 120;
const formatters = new Map();
function dateParts(epoch, timezone) {
  if (!formatters.has(timezone)) formatters.set(timezone, new Intl.DateTimeFormat('en-US', {
    timeZone: timezone, year: 'numeric', month: '2-digit', day: '2-digit',
    hour: '2-digit', minute: '2-digit', second: '2-digit', hourCycle: 'h23'
  }));
  return Object.fromEntries(formatters.get(timezone).formatToParts(new Date(epoch * 1000)).filter(p => p.type !== 'literal').map(p => [p.type, Number(p.value)]));
}
export function dayKey(epoch, timezone) {
  const p = dateParts(epoch, timezone);
  return `${p.year}${String(p.month).padStart(2, '0')}${String(p.day).padStart(2, '0')}`;
}
function shiftKey(key, offset) {
  const d = new Date(Date.UTC(+key.slice(0, 4), +key.slice(4, 6) - 1, +key.slice(6, 8) + offset));
  return d.toISOString().slice(0, 10).replaceAll('-', '');
}
export function serviceBase(key, timezone) {
  const intended = Date.UTC(+key.slice(0, 4), +key.slice(4, 6) - 1, +key.slice(6, 8), 12) / 1000;
  let guess = intended;
  for (let i = 0; i < 3; i++) {
    const p = dateParts(guess, timezone);
    const local = Date.UTC(p.year, p.month - 1, p.day, p.hour, p.minute, p.second) / 1000;
    guess += intended - local;
  }
  return guess - 43200;
}
export function serviceActive(catalog, id, key) {
  const exception = catalog.exceptions.findLast(e => e.serviceID === id && e.date === key);
  if (exception) return exception.added;
  const weekday = new Date(Date.UTC(+key.slice(0, 4), +key.slice(4, 6) - 1, +key.slice(6, 8))).getUTCDay() + 1;
  return catalog.services.some(s => s.id === id && s.start <= key && s.end >= key && s.weekdays.includes(weekday));
}

function estimate(stop, trip, update, base, scheduled) {
  if (!update) return { time: scheduled, live: false };
  let delay = update.delay, absolute;
  const sequence = s => s.sequence ?? trip.stops.find(x => x.stopID === s.stopID)?.sequence ?? Infinity;
  for (const change of [...update.stops].sort((a, b) => sequence(a) - sequence(b))) {
    const seq = sequence(change), exact = seq === stop.sequence;
    if (seq > stop.sequence) break;
    if (change.relationship === 1) { if (exact) return { skipped: true }; continue; }
    if (change.relationship === 2) { delay = undefined; absolute = undefined; continue; }
    const e = change.arrival ?? change.departure;
    if (e?.time !== undefined) {
      if (exact) absolute = e.time;
      const reference = trip.stops.find(s => s.sequence === seq), sec = reference?.arrival ?? reference?.departure;
      if (sec != null) delay = e.time - base - sec;
    } else if (e?.delay !== undefined) delay = e.delay;
  }
  return { time: absolute ?? (delay !== undefined ? scheduled + delay : scheduled), live: absolute !== undefined || delay !== undefined };
}

export function arrivals(catalog, track, feed, now = Date.now() / 1000, limit = 3) {
  const usable = feed && isFresh(feed.timestamp, now) ? feed : undefined;
  const today = dayKey(now, catalog.timezone), result = [];
  for (let offset = -1; offset <= 1; offset++) {
    const key = shiftKey(today, offset), base = serviceBase(key, catalog.timezone);
    for (const trip of catalog.trips) {
      if (trip.routeID !== track.routeID || (track.directionID != null && trip.directionID !== track.directionID) || !serviceActive(catalog, trip.serviceID, key)) continue;
      const update = usable?.trips.find(u => u.trip.tripID === trip.id && (!u.trip.startDate || u.trip.startDate === key) && isFresh(u.timestamp ?? usable.timestamp, now));
      if ([3, 7].includes(update?.trip.relationship)) continue;
      for (const stop of trip.stops) {
        if (stop.stopID !== track.stopID || !stop.pickupAllowed) continue;
        const seconds = stop.arrival ?? stop.departure;
        if (seconds == null) continue;
        const prediction = estimate(stop, trip, update, base, base + seconds);
        if (prediction.skipped || prediction.time < now - 30 || prediction.time > now + 43200) continue;
        result.push({ id: `${trip.id}:${key}:${stop.sequence}`, tripID: trip.id, time: prediction.time,
          isRealtime: prediction.live, headsign: stop.headsign || trip.headsign,
          sourceTimestamp: prediction.live ? update.timestamp ?? usable.timestamp : undefined });
      }
    }
  }
  for (const update of usable?.trips ?? []) {
    if (catalog.trips.some(t => t.id === update.trip.tripID) || update.trip.routeID !== track.routeID || track.directionID != null || [3, 7].includes(update.trip.relationship) || !isFresh(update.timestamp ?? usable.timestamp, now)) continue;
    for (const stop of update.stops) {
      const time = stop.arrival?.time ?? stop.departure?.time;
      if (stop.stopID !== track.stopID || stop.relationship !== 0 || time == null || time < now - 30 || time > now + 43200) continue;
      result.push({ id: `added:${update.trip.tripID}:${time}`, tripID: update.trip.tripID, time, isRealtime: true,
        headsign: 'Additional service', sourceTimestamp: update.timestamp ?? usable.timestamp });
    }
  }
  return result.sort((a, b) => a.time - b.time).slice(0, limit);
}

export function validateTracks(catalog, tracks) {
  if (!Array.isArray(tracks) || tracks.length < 1 || tracks.length > 2) throw Error('Choose one or two tracks');
  const ids = new Set();
  return tracks.map(t => {
    const route = catalog.routes.find(r => r.id === t.routeID);
    if (!t || typeof t.id !== 'string' || !/^[A-Za-z0-9-]{1,80}$/.test(t.id) || ids.has(t.id) ||
        !route?.stopIDs.includes(t.stopID) || typeof t.label !== 'string' || !t.label.trim() || t.label.length > 24 ||
        (t.directionID != null && ![0, 1].includes(t.directionID))) throw Error('Invalid route, stop, direction, or label');
    ids.add(t.id);
    return { id: t.id, routeID: t.routeID, stopID: t.stopID, directionID: t.directionID ?? null, label: t.label.trim(), isPinned: true };
  });
}

export function contentState(catalog, tracks, feed, now = Date.now() / 1000) {
  const sourceTimes = [];
  const entries = tracks.slice(0, 2).map(track => {
    const next = arrivals(catalog, track, feed, now, 1)[0];
    if (next?.sourceTimestamp !== undefined) sourceTimes.push(next.sourceTimestamp);
    return { id: track.id, label: track.label,
      routeName: (catalog.routes.find(r => r.id === track.routeID)?.shortName || track.routeID).slice(0, 12),
      stopName: (catalog.stops.find(s => s.id === track.stopID)?.name || `Stop ${track.stopID}`).slice(0, 100),
      arrivalEpoch: next?.time ?? null, isRealtime: next?.isRealtime ?? false };
  });
  return { entries, updatedAt: now, validUntil: Math.min(now + 120, ...sourceTimes.map(t => t + 120)), remoteUpdates: true };
}
