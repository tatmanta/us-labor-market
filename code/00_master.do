*===============================================================================================
* File:      00_master.do
* Purpose:   Run the whole pipeline in order: BLS refresh (optional), steps 01-14, R charts, branding.
* Inputs:    data/raw/ (BLS, Census, CBO, DOL files; IPUMS extract for steps 10 and 12)
* Outputs:   output/tables/, output/figures/, output/logs/, data/clean/
* Supports:  Every number and chart in the Dec 9, 2026 post
*            Post: Substack, Dec 9, 2026 ("Spent a Tuesday Night Trying to Prove Justin Wolfers Wrong")
* Author:    Travis A. Tatman
* Date:      Dec 9, 2026
*===============================================================================================
version 17
clear all
set more off
set scheme s1color

global PROJ "`c(pwd)'"
adopath + "$PROJ/code"   // loads savefig + figs
capture confirm file "$PROJ/code/series.csv"
if _rc {
    di as error "Run this from the project root (the folder that holds code/)."
    exit 601
}
global CODE "$PROJ/code"
global RAW  "$PROJ/data/raw"
global CLEAN "$PROJ/data/clean"
global FIG  "$PROJ/output/figures"
global TAB  "$PROJ/output/tables"
global LOGS "$PROJ/output/logs"
foreach d in "$PROJ/output" "$FIG" "$TAB" "$LOGS" "$CLEAN" {
    capture mkdir "`d'"
}

* Headline results file: every do-file appends rows with  hl "section" "item" value
capture program drop hl
program define hl
    args section item value
    tempname fh
    file open `fh' using "$TAB/headline_results.csv", write append
    file write `fh' `"`section',`item',"' %12.4f (`value') _n
    file close `fh'
    di as result "`section' | `item' = " %9.3f (`value')
end
tempname h0
file open `h0' using "$TAB/headline_results.csv", write replace
file write `h0' "section,item,value" _n
file close `h0'

* Refresh BLS data (script skips the download if data/raw/bls_long.csv is under 12 hours old)
if "$FETCH" == "" global FETCH 0   // 0 = use the saved data/raw/bls_long.csv (published numbers); 1 = refresh from the BLS API
if $FETCH shell python3 "$CODE/fetch_bls.py"

* IPUMS step (10) runs before 11-14: 13 and 14 read 10b/10d/10g tables (fixed Dec 9, verified on a clean rerun)
foreach f in 01_import 02_wolfers_replication 03_ur_decomposition 04_holes 05_older_workers 06_treadmill 07_immigration 08_causes 09_hidden_slack {
    capture log close L`f'
    log using "$LOGS/`f'.log", replace text name(L`f')
    global CURRENT_DO "`f'.do"
    do "$CODE/`f'.do"
    log close L`f'
}
* IPUMS_GUARD: steps 10 and 12 read the IPUMS-CPS extract, which is not redistributed.
local ipx : dir "$RAW/ipums" files "cps_*.dta"
if `"`ipx'"' == "" {
    di as error "Steps 01-09 finished. Steps 10-14 need the IPUMS-CPS extract (data/raw/ipums/cps_*.dta), which this repo does not include."
    di as error "See data/raw/ipums/README.md for the extract spec. The saved results are in output/tables and output/figures/r_post."
    exit 601
}
* IPUMS microdata (10_ipums_flows, about 70 seconds). Skipped when data/clean/ipums_prepped.dta
* is newer than the newest extract in data/raw/ipums/; cached headline rows are restored instead.
* Force a rerun with:  global IPUMS_FORCE 1  before running this file.
if "$IPUMS_FORCE" == "" global IPUMS_FORCE 0
tempfile fresh
shell python3 "$CODE/ipums_cache.py" fresh "`fresh'"
tempname fh
file open `fh' using "`fresh'", read text
file read `fh' isfresh
file close `fh'
if "`isfresh'" == "1" & !$IPUMS_FORCE {
    di as txt "10_ipums_flows skipped (prepped file is newer than the extract); cached rows restored."
    shell python3 "$CODE/ipums_cache.py" restore
}
else {
    capture log close L10
    log using "$LOGS/10_ipums_flows.log", replace text name(L10)
    global CURRENT_DO "10_ipums_flows.do"
    do "$CODE/10_ipums_flows.do"
    log close L10
    shell python3 "$CODE/ipums_cache.py" save
}
foreach f in 11_inflow_outflow 12_ui_exhaustion 13_causes_ranked 14_post_charts {
    capture log close L`f'
    log using "$LOGS/`f'.log", replace text name(L`f')
    global CURRENT_DO "`f'.do"
    do "$CODE/`f'.do"
    log close L`f'
}
global CURRENT_DO ""
* Publication charts: R (ggplot2/ggdist/patchwork) draws the four Substack charts from Stata's
* outputs (bls_monthly.dta, 08_draws.dta, 08_causes_summary.csv, 10d_ft_epop_monthly.csv).
* No estimates are computed in R. Output: output/figures/r_post/ (logo card stamped in R).
if "$RSCRIPT" == "" global RSCRIPT "/usr/local/bin/Rscript"
capture confirm file "$RSCRIPT"
if !_rc shell "$RSCRIPT" "$CODE/r/post_charts.R" "$PROJ"
else di as txt "Rscript not found at $RSCRIPT, so the R charts were skipped. Set global RSCRIPT to your Rscript path."
* Last step: branded copies (credit + logo) of every PNG, incl. charts exported with plain graph export
local py : env HOME
capture confirm file "`py'/.venvs/unemp2026/bin/python"
if !_rc shell "`py'/.venvs/unemp2026/bin/python" "$PROJ/code/brand_fig.py" --all
di as result "All done. Tables in $TAB, figures in $FIG."
