*===============================================================================================
* File:      01_import.do
* Purpose:   Reshape the BLS long file into a wide monthly time series with derived rates and levels.
* Inputs:    data/raw/bls_long.csv, data/raw/bls_labels.csv
* Outputs:   data/clean/bls_monthly.dta
* Supports:  Every later step (all BLS-based numbers)
*            Post: Substack, Dec 9, 2026 ("Spent a Tuesday Night Trying to Prove Justin Wolfers Wrong")
* Author:    Travis A. Tatman
* Date:      Dec 8, 2026
*===============================================================================================
import delimited using "$RAW/bls_long.csv", varnames(1) clear stringcols(1 2)
keep var year month value
reshape wide value, i(year month) j(var) string
rename value* *
gen date = ym(year, month)
format date %tm
tsset date
order date year month

* Labels from the series map
preserve
import delimited using "$RAW/bls_labels.csv", varnames(1) clear stringcols(_all)
local n = _N
forvalues i = 1/`n' {
    local v`i' = var[`i']
    local l`i' = label[`i'] + " [" + series_id[`i'] + "]"
}
restore
forvalues i = 1/`n' {
    capture label variable `v`i'' "`l`i''"
}

* Flow-based transition rates (share of last month's unemployed)
gen jf_rate = 100 * f_ue / L.unemp
label var jf_rate "Job-finding rate: U->E / unemployed last month (%)"
gen exitn_rate = 100 * f_un / L.unemp
label var exitn_rate "Exit rate: U->N / unemployed last month (%)"
gen sep_rate = 100 * f_eu / L.emp
label var sep_rate "Separation rate: E->U / employed last month (%)"
gen ratio_un_ue = f_un / f_ue
label var ratio_un_ue "U->N flows per U->E flow"
gen ltu_share = 100 * u_27p / unemp
label var ltu_share "Long-term unemployed (27+ wks) share of unemployed (%)"
gen u6_gap = u6 - ur
label var u6_gap "U-6 minus U-3 (pp)"
gen pt_econ_share = 100 * pt_econ / lf
label var pt_econ_share "Part-time for economic reasons, % of labor force"
gen nilf_want_share = 100 * nilf_want / (lf + nilf)
label var nilf_want_share "NILF wanting a job, % of population"

foreach r in loser leaver reent newent {
    gen sh_`r' = 100 * u_`r' / (u_loser + u_leaver + u_reent + u_newent)
}
label var sh_loser  "Job losers, % of unemployed"
label var sh_leaver "Job leavers, % of unemployed"
label var sh_reent  "Reentrants, % of unemployed"
label var sh_newent "New entrants, % of unemployed"

* NSA age groups: population shares, LFPR, EPOP (7 groups that sum to 16+)
global G7 1619 2024 2534 3544 4554 5564 65p
egen n_pop_sum = rowtotal(n_pop_1619 n_pop_2024 n_pop_2534 n_pop_3544 n_pop_4554 n_pop_5564 n_pop_65p)
foreach g of global G7 {
    gen s_`g'  = n_pop_`g' / n_pop_sum
    gen np_`g' = 100 * n_lf_`g' / n_pop_`g'
    gen ne_`g' = 100 * n_emp_`g' / n_pop_`g'
    label var s_`g'  "Population share `g' (NSA)"
    label var np_`g' "LFPR `g' (NSA, computed)"
    label var ne_`g' "EPOP `g' (NSA, computed)"
}
gen n_lfpr = 100 * n_lf / n_pop
label var n_lfpr "LFPR 16+ (NSA, computed)"

* 12-month trailing moving averages for the NSA series (removes seasonality)
foreach v of varlist s_* np_* ne_* n_lfpr {
    tssmooth ma ma12_`v' = `v', window(11 1 0)
    replace ma12_`v' = . if missing(L11.`v')
    local lab : variable label `v'
    label var ma12_`v' "12-mo avg: `lab'"
}
foreach v in ratio_un_ue jf_rate exitn_rate {
    tssmooth ma ma3_`v' = `v', window(2 1 0)
    label var ma3_`v' "3-mo avg: `: variable label `v''"
}

* Implied prime-age population from SA employment and EPOP
gen pop_2554_impl = emp_2554 / (epop_2554/100)
label var pop_2554_impl "Implied pop 25-54 = emp/EPOP (thous)"

compress
save "$CLEAN/bls_monthly.dta", replace
summarize date
di "Latest month: " %tm r(max)
