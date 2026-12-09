#!/usr/bin/env python3
"""Pull every series in code/series.csv from the BLS Public Data API v2.

Usage:  python3 code/fetch_bls.py [--start 2000] [--force]
Writes: data/raw/bls_long.csv  (series_id,var,year,month,value)
        data/raw/bls_labels.csv (var,label)  -> used by Stata to label vars

No key: 25 series x 10 years per query, 25 queries/day.
Free key (https://data.bls.gov/registrationEngine/): 50 series x 20 years,
500 queries/day. Set it with:  export BLS_API_KEY=xxxx
The script skips the download if bls_long.csv is under 12 hours old
(use --force to override), so re-running Stata won't burn your daily quota.
"""
import csv, json, os, sys, time, datetime, urllib.request, argparse

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
RAW = os.path.join(ROOT, "data", "raw")
OUT = os.path.join(RAW, "bls_long.csv")
URL = "https://api.bls.gov/publicAPI/v2/timeseries/data/"

ap = argparse.ArgumentParser()
ap.add_argument("--start", type=int, default=2000)
ap.add_argument("--force", action="store_true")
a = ap.parse_args()

if not a.force and os.path.exists(OUT) and time.time() - os.path.getmtime(OUT) < 12 * 3600:
    print(f"bls_long.csv is fresh ({OUT}); skipping download. Use --force to refetch.")
    sys.exit(0)

with open(os.path.join(ROOT, "code", "series.csv")) as f:
    series = list(csv.DictReader(f))
idmap = {s["series_id"]: s["var"] for s in series}
key = os.environ.get("BLS_API_KEY")
per_q, span = (50, 20) if key else (25, 10)
end = datetime.date.today().year

rows, missing = [], set(idmap)
ids = list(idmap)
for i in range(0, len(ids), per_q):
    chunk = ids[i:i + per_q]
    for y0 in range(a.start, end + 1, span):
        y1 = min(y0 + span - 1, end)
        body = {"seriesid": chunk, "startyear": str(y0), "endyear": str(y1)}
        if key:
            body["registrationkey"] = key
        req = urllib.request.Request(URL, data=json.dumps(body).encode(),
                                     headers={"Content-Type": "application/json"})
        d = json.load(urllib.request.urlopen(req, timeout=120))
        if d.get("status") != "REQUEST_SUCCEEDED":
            sys.exit(f"BLS API error {y0}-{y1}: {d.get('message')}")
        for m in d.get("message", []):
            if "does not exist" in m or "threshold" in m.lower():
                print("  note:", m)
        for s in d["Results"]["series"]:
            for x in s["data"]:
                if not x["period"].startswith("M") or x["period"] == "M13":
                    continue
                try:
                    v = float(x["value"])
                except ValueError:
                    continue  # '-' = not available
                rows.append((s["seriesID"], idmap[s["seriesID"]], int(x["year"]),
                             int(x["period"][1:]), v))
                missing.discard(s["seriesID"])
        print(f"  got {len(chunk)} series {y0}-{y1}")
        time.sleep(1)

os.makedirs(RAW, exist_ok=True)
with open(OUT, "w", newline="") as f:
    w = csv.writer(f)
    w.writerow(["series_id", "var", "year", "month", "value"])
    w.writerows(sorted(rows))
with open(os.path.join(RAW, "bls_labels.csv"), "w", newline="") as f:
    w = csv.writer(f)
    w.writerow(["var", "label", "series_id"])
    for s in series:
        w.writerow([s["var"], s["label"], s["series_id"]])
print(f"Wrote {len(rows)} obs for {len(idmap) - len(missing)} series -> {OUT}")
if missing:
    print("NO DATA for:", ", ".join(sorted(missing)))
print("Pulled", datetime.datetime.now().isoformat(timespec="minutes"))
