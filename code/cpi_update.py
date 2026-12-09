#!/usr/bin/env python3
"""CPI-day update (Dec 10, 2026, 8:30 a.m. ET release of November CPI + Real Earnings).

Run:  python3 code/cpi_update.py            (prints the numbers and a ready sentence)
      python3 code/cpi_update.py --write    (also swaps the sentence between <!-- CPI --> and <!-- /CPI --> in the draft)

Series (BLS API v2, unkeyed):
  CUUR0000SA0      CPI-U all items, NSA (year-over-year uses NSA, as BLS does)
  CUUR0000SA0L1E   CPI-U core (less food and energy), NSA
  CES0500000003    Average hourly earnings, total private, SA (nominal $)
  CES0500000013    Real average hourly earnings, total private, SA (1982-84 $)
If the November values are missing, the release isn't out yet (or BLS skipped the comparison): it says so and changes nothing.
"""
import json, os, re, sys, urllib.request

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
DRAFT = os.path.join(ROOT, "notes", "substack_draft_v1.md")
SERIES = {"CUUR0000SA0": "cpi", "CUUR0000SA0L1E": "core", "CES0500000003": "ahe", "CES0500000013": "real_ahe"}
Y, M = 2026, "M11"

def fetch():
    body = json.dumps({"seriesid": list(SERIES), "startyear": "2025", "endyear": "2026"}).encode()
    req = urllib.request.Request("https://api.bls.gov/publicAPI/v2/timeseries/data/", data=body,
                                 headers={"Content-type": "application/json", "User-Agent": "research-script"})
    out = json.load(urllib.request.urlopen(req, timeout=60))
    if out.get("status") != "REQUEST_SUCCEEDED":
        sys.exit(f"BLS API: {out.get('status')} {out.get('message')}")
    d = {}
    for s in out["Results"]["series"]:
        d[SERIES[s["seriesID"]]] = {(int(r["year"]), r["period"]): float(r["value"])
                                    for r in s["data"] if r["value"] not in ("-", "")}
    return d

def yoy(s):
    a, b = s.get((Y, M)), s.get((Y - 1, M))
    return None if a is None or b is None else 100 * (a / b - 1)

d = fetch()
r = {k: yoy(v) for k, v in d.items()}
for k, v in r.items():
    print(f"{k:9} Nov {Y} vs Nov {Y-1}: " + ("not available yet" if v is None else f"{v:+.1f}%"))
if r["cpi"] is None or r["real_ahe"] is None:
    sys.exit("November CPI / real earnings not in the API yet. Nothing changed. Try again after 8:30 a.m. ET.")

sent = (f"Wages grew {r['ahe']:.1f}% over the past year, but prices rose {r['cpi']:.1f}%, so real hourly earnings "
        f"{'fell' if r['real_ahe'] < 0 else 'rose'} {abs(r['real_ahe']):.1f}% in the year to November "
        f"([BLS Real Earnings](https://www.bls.gov/news.release/realer.nr0.htm); "
        f"[CPI](https://www.bls.gov/news.release/cpi.nr0.htm)).")
print("\nSentence:\n" + sent)

if "--write" in sys.argv:
    s = open(DRAFT).read()
    new, n = re.subn(r"(<!-- CPI -->)(.*?)(<!-- /CPI -->)", lambda m: m.group(1) + sent + m.group(3), s, flags=re.S)
    if n != 1:
        sys.exit(f"Found {n} CPI markers in the draft; expected 1. Draft not changed.")
    open(DRAFT, "w").write(new)
    print(f"\nDraft updated: {DRAFT}")
