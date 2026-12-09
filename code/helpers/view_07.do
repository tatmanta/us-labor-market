*===============================================================================================
* File:      view_07.do
* Purpose:   Show the immigration-scenario tables and chart from step 07.
* Inputs:    output/tables/07*.csv, output/figures/gph/07_*.gph
* Outputs:   Results window and graphs only
* Supports:  Interactive helper (not run by 00_master.do)
* Author:    Travis A. Tatman
* Date:      Dec 8, 2026
*===============================================================================================
* Run from the project root:  do code/helpers/view_07.do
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

* 07a. Census measured net international migration (thousands, years to July 1)
import delimited using "output/tables/07a_census_components.csv", clear
format popestimate %12.0fc
format npopchg births deaths naturalchg internationalmig %9.0fc
list year popestimate npopchg naturalchg internationalmig, noobs abbrev(16)

* 07b. 2026 scenarios: net immigration, implied adult foreign-born growth, phantom adults removed from CPS
import delimited using "output/tables/07b_scenarios.csv", clear stringcols(2 8)
format nim adult_growth phantom pop16_nov26 %9.0fc
format ur_nov26 %6.2f
list scenario nim adult_growth phantom ur_nov26, noobs abbrev(14)

* 07c. Labor-force change Nov25->Nov26 by scenario (thousands); shares of shortfall vs 2023-24 pace (%)
import delimited using "output/tables/07c_decomp_by_scenario.csv", clear stringcols(2)
format popg aging withn dlf demp dpop slowdown aging_prop shortfall %9.0fc
format sh_* %6.1f
format ur_nov26 ur_fbrates %6.2f
list scenario popg aging withn dlf slowdown shortfall, noobs abbrev(12)
list scenario sh_slowdown sh_aging sh_within ur_nov26, noobs abbrev(12)
graph use "output/figures/gph/07_lf_decomp_scenarios.gph", name(main, replace)
