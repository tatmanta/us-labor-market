*===============================================================================================
* File:      view_08.do
* Purpose:   Show the probabilistic causes table and waterfall chart from step 08.
* Inputs:    output/tables/08_causes_summary.csv, output/figures/gph/08_*.gph
* Outputs:   Results window and graphs only
* Supports:  Interactive helper (not run by 00_master.do)
* Author:    Travis A. Tatman
* Date:      Dec 8, 2026
*===============================================================================================
* Run from the project root:  do code/helpers/view_08.do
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

* Contribution of each cause to the U-3 change Nov 2025 -> Nov 2026 (pp, SA-scaled), Monte Carlo
* share_med = % of the drop (positive = helped pull U-3 down); p_largest = P(single largest downward cause)
import delimited using "output/tables/08_causes_summary.csv", clear stringcols(2)
format median p5 p25 p75 p95 %7.3f
format share_* %6.1f
format p_largest %5.2f
list row median p5 p95 share_med p_largest, noobs abbrev(12) sep(0)
graph use "output/figures/gph/08_causes_waterfall.gph", name(main, replace)
