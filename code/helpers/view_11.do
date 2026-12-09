*===============================================================================================
* File:      view_11.do
* Purpose:   Show the inflow/outflow results from step 11.
* Inputs:    output/tables/11*.csv, output/figures/gph/11_*.gph
* Outputs:   Results window and graphs only
* Supports:  Interactive helper (not run by 00_master.do)
* Author:    Travis A. Tatman
* Date:      Dec 9, 2026
*===============================================================================================
* Run from the project root:  do code/helpers/view_11.do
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

* A. Monthly gross flows into and out of unemployment, Dec 2025 - Nov 2026 (thousands, SA)
import delimited using "output/tables/11a_flow_accounting.csv", clear
list mon f_eu f_nu f_ue f_un inflow outflow netflow cum_net unemp, noobs sep(0) abbrev(10)

* B. Contributions to the change in steady-state unemployment (pp), main and alt windows
import delimited using "output/tables/11b_ustar_decomp.csv", clear
format base endv %7.4f
format contrib %7.3f
list window rate base endv contrib, noobs sepby(window)

* C. Monthly transition rates (% of origin stock): 2017-19 vs Jun-Nov 2026
import delimited using "output/tables/11c_rates_vs_2017_19.csv", clear
format m1719_4pct m1719_all now_2026h2 diff_vs_4pct %8.3f
list, noobs sep(0) abbrev(14)

graph use "output/figures/gph/11_ustar_decomp.gph", name(main, replace)
