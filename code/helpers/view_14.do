*===============================================================================================
* File:      view_14.do
* Purpose:   Show the Stata drafts of post Charts 1-4 and the numbers behind each.
* Inputs:    data/clean/bls_monthly.dta, output/tables/, output/figures/gph/tatman_0*.gph
* Outputs:   Results window and graphs only
* Supports:  Interactive helper (not run by 00_master.do)
* Author:    Travis A. Tatman
* Date:      Dec 9, 2026
*===============================================================================================
* Run from the project root:  do code/helpers/view_14.do Charts open as named windows P1..P4.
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

* P1 prime-age EPOP, last 13 months
use "data/clean/bls_monthly.dta", clear
list date epop_2554 if date >= tm(2025m11), noobs sep(0)

* P2 ranked causes (pp contribution to the U-3 change, Nov 2025 -> Nov 2026)
import delimited using "output/tables/08_causes_summary.csv", clear
keep if ord <= 5
format median p5 p25 p75 p95 %6.2f
list row median p25 p75 p5 p95, noobs sep(0) abbrev(12)

* P4 full-time vs headline prime-age EPOP (IPUMS), last 6 months
import delimited using "output/tables/10d_ft_epop_monthly.csv", clear
list in -6/l, noobs sep(0)

graph use "output/figures/gph/tatman_01_prime-age-employment.gph",     name(P1, replace)
graph use "output/figures/gph/tatman_02_unemployment-drop-causes.gph",      name(P2, replace)
graph use "output/figures/gph/tatman_03_layoffs-vs-hiring.gph", name(P3, replace)
graph use "output/figures/gph/tatman_04_full-time-work.gph", name(P4, replace)
