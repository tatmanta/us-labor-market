*===============================================================================================
* File:      view_12.do
* Purpose:   Show the benefit-exhaustion results from step 12.
* Inputs:    output/tables/12*.csv, output/figures/gph/12_*.gph
* Outputs:   Results window and graphs only
* Supports:  Interactive helper (not run by 00_master.do)
* Author:    Travis A. Tatman
* Date:      Dec 9, 2026
*===============================================================================================
* Run from the project root:  do code/helpers/view_12.do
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

* Excess chance (pp) that a job loser leaves the labor force in the 0-4 weeks after
* their state's benefits run out, vs re-entrants/new entrants (placebo).
* un1 = leaves labor force next month; ue1 = finds a job next month
import delimited using "output/tables/12b_did.csv", clear
format b se lo hi %7.2f
list, noobs sep(0) abbrev(12)

* What that does to U-3 (stock_pp_ur = how much lower U-3 is because of the excess exits)
import delimited using "output/tables/12c_effect.csv", clear
format excess_hazard_pp npost_k monthly_excess_k annual_excess_k stock_k %8.1f
format flow_pp_lf stock_pp_ur %8.3f
list period bound excess_hazard_pp npost_k annual_excess_k stock_k stock_pp_ur, noobs sep(3) abbrev(16)

* DOL: benefit exhaustions (final payments) and the exhaustion rate
import delimited using "output/tables/12d_dol_exhaustions.csv", clear
graph use "output/figures/gph/12a_hazard_by_duration.gph", name(main, replace)
