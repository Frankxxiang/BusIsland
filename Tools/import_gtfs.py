#!/usr/bin/env python3
"""Convert CAT's public GTFS ZIP to the small, shared app/server catalog."""
import argparse
import csv
import datetime
import io
import json
from pathlib import Path
import urllib.request
import zipfile

ROOT = Path(__file__).resolve().parents[1]
SOURCE = "https://s3.amazonaws.com/etatransit.gtfs/catpublic.etaspot.net/gtfs.zip"


def convert(data):
    archive = zipfile.ZipFile(io.BytesIO(data))

    def rows(name):
        if name not in archive.namelist():
            return []
        return list(csv.DictReader(io.StringIO(archive.read(name).decode("utf-8-sig"))))

    def seconds(value):
        if not value:
            return None
        h, m, s = map(int, value.split(":"))
        return h * 3600 + m * 60 + s

    stop_times = {}
    for row in rows("stop_times.txt"):
        stop_times.setdefault(row["trip_id"], []).append({
            "stopID": row["stop_id"], "sequence": int(row["stop_sequence"]),
            "arrival": seconds(row["arrival_time"]), "departure": seconds(row["departure_time"]),
            "headsign": row.get("stop_headsign", ""),
            "pickupAllowed": row.get("pickup_type", "0") != "1",
        })
    trips = [{"id": r["trip_id"], "routeID": r["route_id"], "serviceID": r["service_id"],
              "directionID": int(r["direction_id"]) if r.get("direction_id") else None,
              "headsign": r.get("trip_headsign", ""),
              "stops": sorted(stop_times.get(r["trip_id"], []), key=lambda s: s["sequence"])}
             for r in rows("trips.txt")]
    route_stops = {}
    for trip in trips:
        route_stops.setdefault(trip["routeID"], set()).update(s["stopID"] for s in trip["stops"] if s["pickupAllowed"])
    info = (rows("feed_info.txt") or [{}])[0]
    days = ["sunday", "monday", "tuesday", "wednesday", "thursday", "friday", "saturday"]
    return {
        "version": info.get("feed_version", "unknown"),
        "generatedAt": datetime.datetime.now(datetime.timezone.utc).timestamp(),
        "source": SOURCE,
        "validFrom": info.get("feed_start_date", ""), "validThrough": info.get("feed_end_date", ""),
        "timezone": (rows("agency.txt") or [{}])[0].get("agency_timezone", "America/New_York"),
        "routes": [{"id": r["route_id"], "shortName": r["route_short_name"],
                    "longName": r["route_long_name"], "color": r.get("route_color") or "B8F3B1",
                    "stopIDs": sorted(route_stops.get(r["route_id"], []))} for r in rows("routes.txt")],
        "stops": [{"id": r["stop_id"], "code": r.get("stop_code") or r["stop_id"],
                   "name": r["stop_name"], "latitude": float(r["stop_lat"]),
                   "longitude": float(r["stop_lon"])} for r in rows("stops.txt")],
        "trips": trips,
        "services": [{"id": r["service_id"], "start": r["start_date"], "end": r["end_date"],
                      "weekdays": [i + 1 for i, d in enumerate(days) if r[d] == "1"]} for r in rows("calendar.txt")],
        "exceptions": [{"serviceID": r["service_id"], "date": r["date"], "added": r["exception_type"] == "1"}
                       for r in rows("calendar_dates.txt")],
    }


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--zip", type=Path, help="Use an already downloaded GTFS ZIP")
    parser.add_argument("--output", type=Path, default=ROOT / "Resources" / "catalog.json")
    args = parser.parse_args()
    raw = args.zip.read_bytes() if args.zip else urllib.request.urlopen(SOURCE, timeout=30).read()
    catalog = convert(raw)
    args.output.parent.mkdir(parents=True, exist_ok=True)
    # Replace atomically: a running server must never read a partial catalog.
    temporary = args.output.with_suffix(".tmp")
    temporary.write_text(json.dumps(catalog, separators=(",", ":")), encoding="utf-8")
    temporary.replace(args.output)
    print(f"Catalog {catalog['version']}: {len(catalog['routes'])} routes, {len(catalog['stops'])} stops, {len(catalog['trips'])} trips")
