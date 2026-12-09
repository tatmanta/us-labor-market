*===============================================================================================
* File:      view_13.do
* Purpose:   Show the ranked causes of the U-3 drop from step 13.
* Inputs:    output/tables/08_causes_summary.csv, output/figures/gph/13_*.gph
* Outputs:   Results window and graphs only
* Supports:  Interactive helper (not run by 00_master.do)
* Author:    Travis A. Tatman
* Date:      Dec 9, 2026
*===============================================================================================
* Run from the project root:  do code/helpers/view_13.do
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

* Ranked causes (Monte Carlo, Nov 2025 -> Nov 2026), pp contribution to the change in U-3
import delimited using "output/tables/08_causes_summary.csv", clear
gen double absm = abs(median)
gen byte isnoise = strpos(row, "noise") > 0
gsort isnoise -absm
format median p5 p25 p75 p95 %6.2f
format share_med p_largest %6.2f
list row median p5 p95 share_med p_largest, noobs sep(0) abbrev(12)

* Same drop through monthly flows (main = 2025 H2 vs Jun-Nov 2026; nov = closest Nov-to-Nov months)
import delimited using "output/tables/11b_ustar_decomp.csv", clear
keep if inlist(window, "main", "nov")
format base endv contrib %8.4f
list, noobs sepby(window)

graph use "output/figures/gph/13_causes_ranked.gph", name(main, replace)
