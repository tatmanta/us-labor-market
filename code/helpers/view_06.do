*===============================================================================================
* File:      view_06.do
* Purpose:   Show the treadmill tables and waterfall chart from step 06.
* Inputs:    output/tables/06*.csv, output/figures/gph/06_*.gph
* Outputs:   Results window and graphs only
* Supports:  Interactive helper (not run by 00_master.do)
* Author:    Travis A. Tatman
* Date:      Dec 8, 2026
*===============================================================================================
* Run from the project root:  do code/helpers/view_06.do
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

* B. Labor-force change split (thousands): population growth + aging mix + within-age behavior
import delimited using "output/tables/06b_lf_decomposition.csv", clear
format popg-dlfnb %9.0fc
list window popg aging withn dlf demp popfb popnb, noobs abbrev(10)

* C. U-3 counterfactuals at Nov 2026 (NSA %)
import delimited using "output/tables/06c_ur_counterfactuals.csv", clear
format ur %6.2f
list, noobs abbrev(20)

* A. Baseline, Nov 2025 (0) vs Nov 2026 (1). Groups 1619..65p = age; fb/nb = foreign/native-born 16+
import delimited using "output/tables/06a_baseline.csv", clear stringcols(1)
format pop0 pop1 dpop lf0 lf1 dlf emp0 emp1 demp un0 un1 dun %9.0fc
format lfpr0 lfpr1 dlfpr ur0 ur1 dur popsh0 popsh1 dpopsh %6.2f
list group pop0 pop1 dpop lf0 lf1 dlf emp0 emp1 demp, noobs sep(8) abbrev(8)
list group un0 un1 dun lfpr0 lfpr1 dlfpr ur0 ur1 dur popsh0 popsh1 dpopsh, noobs sep(8) abbrev(8)
graph use "output/figures/gph/06_lf_waterfall.gph", name(main, replace)
