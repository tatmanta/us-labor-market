*===============================================================================================
* File:      view_05b.do
* Purpose:   Show the 'who pulled U-3 down' table from step 05.
* Inputs:    output/tables/05b_ur_contributions_by_age.csv
* Outputs:   Results window only
* Supports:  Interactive helper (not run by 00_master.do)
* Author:    Travis A. Tatman
* Date:      Dec 8, 2026
*===============================================================================================
* Run from the project root:  do code/helpers/view_05b.do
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
import delimited using "output/tables/05b_ur_contributions_by_age.csv", clear
format mix rate total %9.3f
label variable mix "Mix: change in LF share"
label variable rate "Rate: change in own UR"
label variable total "Contribution to dU-3 (pp)"
gen byte o = cond(window=="2025m11->2026m11", 1, cond(strpos(window, "excl"), 2, 3))
sort o group
drop o
list, sepby(window) noobs abbrev(20)
