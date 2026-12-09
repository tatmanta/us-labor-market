#!/usr/bin/env python3
"""Helper for 00_master.do (keeps the slow IPUMS step cached).
  python3 code/ipums_cache.py fresh <flagfile>  -> writes 1 if data/clean/ipums_prepped.dta is
                                                   newer than the newest data/raw/ipums/*.dta, else 0
  python3 code/ipums_cache.py save              -> copies the 10* rows of headline_results.csv
                                                   to output/tables/10_headline_cache.csv
  python3 code/ipums_cache.py restore           -> appends those cached rows back
"""
import glob, os, sys
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
HL = os.path.join(ROOT, "output", "tables", "headline_results.csv")
CACHE = os.path.join(ROOT, "output", "tables", "10_headline_cache.csv")
cmd = sys.argv[1]
if cmd == "fresh":
    prep = os.path.join(ROOT, "data", "clean", "ipums_prepped.dta")
    ex = sorted(glob.glob(os.path.join(ROOT, "data", "raw", "ipums", "*.dta")), key=os.path.getmtime)
    ok = os.path.exists(prep) and os.path.exists(CACHE) and ex and os.path.getmtime(prep) > os.path.getmtime(ex[-1])
    open(sys.argv[2], "w").write("1" if ok else "0")
elif cmd == "save":
    rows = [l for l in open(HL) if l.startswith("10")]
    open(CACHE, "w").writelines(rows)
elif cmd == "restore" and os.path.exists(CACHE):
    with open(HL, "a") as f:
        f.writelines(open(CACHE))
