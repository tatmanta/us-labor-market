#!/usr/bin/env bash
# Refresh this repo from the working project folder. Reads the source only; never writes to it.
#
#   tools/export_from_icloud.sh [SOURCE_DIR]          refresh data, tables, charts
#   tools/export_from_icloud.sh --code [SOURCE_DIR]   also stage the source's code in .export_staging/
#                                                     and print a diff against code/ to merge by hand
#
# The code in this repo was polished for publication (headers, helpers in code/helpers/,
# no personal paths), so source code is never copied over it directly.
# SOURCE_DIR defaults to $UNEMP_SRC, then to the iCloud project folder.
set -euo pipefail

CODE_MODE=0
if [ "${1:-}" = "--code" ]; then CODE_MODE=1; shift; fi
SRC="${1:-${UNEMP_SRC:-$HOME/Library/Mobile Documents/com~apple~CloudDocs/Academic/6 Research/Finance and Economics/Unemployment/2026}}"
DST="$(cd "$(dirname "$0")/.." && pwd)"
[ -f "$SRC/code/00_master.do" ] || { echo "Source not found: $SRC" >&2; exit 1; }

cp_file() {  # cp_file <path relative to the project root>
  mkdir -p "$DST/$(dirname "$1")"
  cp -X "$SRC/$1" "$DST/$1"
}

# 1. Small public raw data (each file under 20 MB). IPUMS microdata is never copied.
for f in data/raw/bls_long.csv data/raw/bls_labels.csv data/raw/bls_pay.csv \
         data/raw/census/NST-EST2025-ALLDATA.csv data/raw/census/nim_2026_scenarios.csv data/raw/census/cbo.txt \
         data/raw/dol/ar5159.csv data/raw/dol/ar539.csv data/raw/dol/state_max_weeks.csv \
         data/raw/ssa/README.md data/raw/ssa/TRTables_TR2026.xlsx data/raw/epi/README.md \
         assets/tat-logo-card-942px.png; do
  cp_file "$f"
done

# 2. The two derived files R needs to redraw the charts without Stata
cp_file data/clean/bls_monthly.dta
cp_file data/clean/08_draws.dta

# 3. Saved results: every table, and the R publication charts (PNG + SVG)
for f in "$SRC"/output/tables/*.csv "$SRC"/output/tables/*.dta \
         "$SRC"/output/figures/r_post/tatman_0[1-6]_*_r.png "$SRC"/output/figures/r_post/tatman_0[1-6]_*_r.svg; do
  cp_file "${f#"$SRC/"}"
done

# 4. Optional: stage the source's code for a manual merge
if [ "$CODE_MODE" = 1 ]; then
  ST="$DST/.export_staging"
  rm -rf "$ST"; mkdir -p "$ST/code/r"
  cp -X "$SRC"/code/*.do "$SRC"/code/*.ado "$SRC"/code/*.py "$SRC"/code/series.csv "$SRC"/code/*.scheme "$ST/code/"
  cp -X "$SRC"/code/r/*.R "$ST/code/r/"
  echo "Source code staged in $ST/code. Differences from the repo (headers and helper moves are expected):"
  diff -rq "$ST/code" "$DST/code" || true
fi

# 5. Checks
find "$DST" -name .DS_Store -not -path "$DST/.git/*" -delete
if grep -rIl "Library/Mobile Documents\|/Users/" "$DST/code" "$DST/data" "$DST/output" 2>/dev/null; then
  echo "WARNING: personal paths in the files above" >&2; exit 1
fi
big=$(find "$DST" \( -path "$DST/.git" -o -path "$DST/data/raw/ipums" \) -prune -o -type f -size +20M -print)
[ -z "$big" ] || { echo "WARNING: files over 20 MB: $big" >&2; exit 1; }
echo "Export done: $DST ($(du -sh "$DST" | cut -f1))"
