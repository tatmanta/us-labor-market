*===============================================================================================
* File:      00_quickstart.do
* Purpose:   Open the raw BLS data and plot a few series to look around.
* Inputs:    data/raw/bls_long.csv
* Outputs:   Results window and graphs only
* Supports:  Interactive helper (not run by 00_master.do)
* Author:    Travis A. Tatman
* Date:      Dec 8, 2026
*===============================================================================================
* Run with Ctrl-D (or the Do button). Safe to re-run; it does not touch the
* files the main pipeline (00_master.do -> 01..04) is building.

clear all
set more off
* Find the project root (works from the root, code/ or code/helpers/)
capture confirm file "code/series.csv"
if _rc capture cd ".."
capture confirm file "code/series.csv"
if _rc capture cd ".."
capture confirm file "code/series.csv"
if _rc {
    di as error "Run this from the project root (the folder that holds code/)."
    exit 601
}
global PROJ "`c(pwd)'"
adopath + "code"   // loads savefig + figs

import delimited using "data/raw/bls_long.csv", varnames(1) clear stringcols(1 2)
drop series_id
reshape wide value, i(year month) j(var) string
rename value* *
gen date = ym(year, month)
format date %tm
tsset date

* labels from the series map
preserve
import delimited using "data/raw/bls_labels.csv", varnames(1) clear
local n = _N
forvalues i = 1/`n' {
    local v`i' = var[`i']
    local l`i' = label[`i']
}
restore
forvalues i = 1/`n' {
    capture label variable `v`i'' "`l`i''"
}
order date year month ur u6 lfpr epop epop_2554 lfpr_2554

* Latest 13 months of the headline numbers
list date ur u6 lfpr epop_2554 lfpr_2554 dur_mean dur_med f_ue f_un ///
    if date >= tm(2025m11), sep(0) noobs abbrev(12)

* Wolfers' chart: prime-age employment-to-population ratio
tsline epop_2554 if date >= tm(2015m1), ///
    xline(`=tm(2023m1)', lpattern(dash)) ///
    title("Prime-age (25-54) employment-population ratio") ytitle("%") xtitle("")

describe, short
