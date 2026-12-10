#!/usr/bin/env python3
"""Pull pay and price series for the pay-vs-prices chart (Dec 10, 2026) -> data/raw/bls_pay.csv.
CES0500000003 avg hourly earnings, private (SA, $); CUUR0000SA0 CPI-U all items (NSA);
CES0500000013 real avg hourly earnings (SA, 1982-84 $, deflated by CPI-W). Unkeyed BLS API v2, 2 queries."""
import csv, json, os, urllib.request
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
S = {"CES0500000003": "ahe", "CUUR0000SA0": "cpi", "CES0500000013": "real_ahe"}
rows = []
for a, b in [("2014", "2023"), ("2024", "2026")]:
    body = json.dumps({"seriesid": list(S), "startyear": a, "endyear": b}).encode()
    req = urllib.request.Request("https://api.bls.gov/publicAPI/v2/timeseries/data/", data=body,
                                 headers={"Content-type": "application/json", "User-Agent": "research-script"})
    out = json.load(urllib.request.urlopen(req, timeout=60))
    assert out["status"] == "REQUEST_SUCCEEDED", out.get("message")
    for s in out["Results"]["series"]:
        for r in s["data"]:
            if r["period"].startswith("M") and r["period"] != "M13" and r["value"] not in ("-", ""):
                rows.append((S[s["seriesID"]], int(r["year"]), int(r["period"][1:]), float(r["value"])))
p = os.path.join(ROOT, "data", "raw", "bls_pay.csv")
with open(p, "w", newline="") as f:
    w = csv.writer(f); w.writerow(["var", "year", "month", "value"]); w.writerows(sorted(rows))
print(p, len(rows), "rows")
