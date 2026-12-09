*===============================================================================================
* File:      05_older_workers.do
* Purpose:   Test whether workers 55+ explain the U-3 drop (4.5 to 4.0, Nov 2025 to Nov 2026).
* Inputs:    data/clean/bls_monthly.dta
* Outputs:   output/tables/05b, 05e, 05f; figures 05a-05f
* Supports:  Findings F9-F10
*            Post: Substack, Dec 9, 2026 ("Spent a Tuesday Night Trying to Prove Justin Wolfers Wrong")
* Author:    Travis A. Tatman
* Date:      Dec 9, 2026
*===============================================================================================
*  A. Older workers' own employment and participation rates vs their growing population share
*  B. Contribution of each age group to the change in U-3, split into mix and rate parts
*  C. Counterfactual U-3 with the 55+ group frozen at Nov 2025
*  D. Unemployed people by age group, indexed to Nov 2025 = 100
*  E. NSA same-month split: 55-64 vs 65+
* Vertical dashed lines mark the January 2025 and January 2026 population-control adjustments.
use "$CLEAN/bls_monthly.dta", clear
summarize date, meanonly
local last = r(max)
local lastlab : di %tm `last'
local lastpretty = trim(string(`last', "%tmMon_CCYY"))
local base = tm(2025m11)
local j25 = tm(2025m1)
local j26 = tm(2026m1)
local jl xline(`j25' `j26', lpattern(dash) lcolor(gs10))

* ---------------------------------------------------------------
* A. Own rates (NSA, 12-month averages) and population / labor-force shares
* ---------------------------------------------------------------
foreach g in 5564 65p {
    gen nur_`g' = 100 * (n_lf_`g' - n_emp_`g') / n_lf_`g'
    label var nur_`g' "Unemployment rate `g' (NSA, computed)"
}
gen s_55p_pop = 100 * (n_pop_5564 + n_pop_65p) / n_pop_sum
egen n_lf_sum = rowtotal(n_lf_1619 n_lf_2024 n_lf_2534 n_lf_3544 n_lf_4554 n_lf_5564 n_lf_65p)
gen s_55p_lf  = 100 * (n_lf_5564 + n_lf_65p) / n_lf_sum
gen s_65p_pop = 100 * n_pop_65p / n_pop_sum
foreach v in s_55p_pop s_55p_lf s_65p_pop nur_5564 nur_65p {
    tssmooth ma ma12_`v' = `v', window(11 1 0)
    replace ma12_`v' = . if missing(L11.`v')
}

twoway (line ma12_ne_5564 date, lcolor(navy)) (line ma12_np_5564 date, lcolor(navy) lpattern(shortdash)) ///
       (line ma12_ne_65p date, lcolor(maroon)) (line ma12_np_65p date, lcolor(maroon) lpattern(shortdash)) ///
       if date >= tm(2015m1), `jl' ///
    legend(order(1 "55-64 employment rate" 2 "55-64 participation" 3 "65+ employment rate" 4 "65+ participation") rows(2) size(small)) ///
    title("Older workers' own rates (12-month averages)") ytitle("% of group population") xtitle("") ///
    note("Source: BLS CPS, not seasonally adjusted, 12-month trailing averages. Dashed verticals = January population controls.", size(vsmall) span) ///
    ylabel(, angle(horizontal)) name(main, replace)
graph export "$FIG/05a_older_own_rates.png", replace width(1600)

twoway (line ma12_s_55p_pop date, lcolor(navy)) (line ma12_s_55p_lf date, lcolor(maroon)) ///
       (line ma12_s_65p_pop date, lcolor(navy) lpattern(shortdash)) ///
       if date >= tm(2015m1), `jl' ///
    legend(order(1 "55+ share of population 16+" 2 "55+ share of labor force" 3 "65+ share of population 16+") rows(2) size(small)) ///
    title("The 55+ group keeps getting bigger") ytitle("%") xtitle("") ///
    note("Source: BLS CPS, not seasonally adjusted, 12-month trailing averages.", size(vsmall) span) ///
    ylabel(, angle(horizontal)) name(main, replace)
graph export "$FIG/05a_older_shares.png", replace width(1600)

* Same-month year-over-year changes (NSA), Nov 2025 -> latest
foreach v in ne_5564 np_5564 ne_65p np_65p nur_5564 nur_65p s_55p_pop s_55p_lf {
    quietly summarize `v' if date == `base', meanonly
    local a = r(mean)
    quietly summarize `v' if date == `last', meanonly
    hl "05a_yoy_nsa" "d_`v'_2025m11_to_`lastlab'" "(r(mean) - `a')"
}
foreach v in epop_55p lfpr_55p ur_55p {
    quietly summarize `v' if date == `base', meanonly
    local a = r(mean)
    quietly summarize `v' if date == `last', meanonly
    hl "05a_yoy_sa" "d_`v'_2025m11_to_`lastlab'" "(r(mean) - `a')"
}

* ---------------------------------------------------------------
* B. Contributions to the change in U-3 by age group (SA, 6 groups)
*    U-3 = sum_g w_g * UR_g,  w_g = LF_g / LF
*    contribution_g = dw_g * (avg UR_g - avg U-3) (mix, centered)  +  avg w_g * dUR_g (rate)
*    Centering matters: sum_g dw_g = 0, so the total mix is unchanged, but a group
*    whose share rises only lowers U-3 if its UR is below the average.
* ---------------------------------------------------------------
global G6 1619 2024 2534 3544 4554 55p
egen lf6 = rowtotal(lf_1619 lf_2024 lf_2534 lf_3544 lf_4554 lf_55p)
gen ur6 = 0
foreach g of global G6 {
    gen w_`g'   = lf_`g' / lf6
    gen urx_`g' = 100 * unemp_`g' / lf_`g'
    replace ur6 = ur6 + w_`g' * urx_`g'
}
label var ur6 "U-3 rebuilt from 6 age groups"

* Peak month of U-3 since Jan 2025
summarize ur6 if date >= tm(2025m1), meanonly
local pk = r(max)
summarize date if date >= tm(2025m1) & abs(ur6 - `pk') < 1e-9, meanonly
local peak = r(min)
local peaklab : di %tm `peak'
di as result "Peak U-3 (6-group rebuild) since 2025m1: " %5.2f `pk' " in `peaklab'"

* Endpoint decomposition into a postfile
tempname pf
tempfile contrib
postfile `pf' str20 window str6 group mix rate total using `contrib'
local wins yoy
if `peak' != `base' local wins yoy peak
foreach w of local wins {
    if "`w'" == "yoy"  local t0 = `base'
    if "`w'" == "peak" local t0 = `peak'
    local t0lab : di %tm `t0'
    quietly summarize ur6 if date == `t0', meanonly
    local U0 = r(mean)
    quietly summarize ur6 if date == `last', meanonly
    local U1 = r(mean)
    foreach g of global G6 {
        foreach k in w urx {
            quietly summarize `k'_`g' if date == `t0', meanonly
            local `k'0 = r(mean)
            quietly summarize `k'_`g' if date == `last', meanonly
            local `k'1 = r(mean)
        }
        local mix  = (`w1' - `w0') * ((`urx0' + `urx1') / 2 - (`U0' + `U1') / 2)
        local rate = (`w0' + `w1') / 2 * (`urx1' - `urx0')
        post `pf' ("`t0lab'->`lastlab'") ("`g'") (`mix') (`rate') (`mix' + `rate')
    }
}

* Robustness: chain month-by-month over Nov 2025 -> latest and drop the Dec->Jan step
sort date
foreach g of global G6 {
    gen cm_`g' = (w_`g' - L.w_`g') * ((urx_`g' + L.urx_`g') / 2 - (ur6 + L.ur6) / 2)
    gen cr_`g' = (w_`g' + L.w_`g') / 2 * (urx_`g' - L.urx_`g')
}
foreach g of global G6 {
    quietly summarize cm_`g' if date > `base' & date <= `last' & date != `j26'
    local m = r(sum)
    quietly summarize cr_`g' if date > `base' & date <= `last' & date != `j26'
    local r = r(sum)
    post `pf' ("excl_Jan2026_step") ("`g'") (`m') (`r') (`m' + `r')
    quietly summarize cm_`g' if date == `j26'
    local m = r(sum)
    quietly summarize cr_`g' if date == `j26'
    local r = r(sum)
    post `pf' ("Jan2026_step_only") ("`g'") (`m') (`r') (`m' + `r')
}
postclose `pf'

preserve
use `contrib', clear
export delimited using "$TAB/05b_ur_contributions_by_age.csv", replace
list, sepby(window) noobs abbrev(20)
local wl `""2025m11->`lastlab'" "excl_Jan2026_step" "Jan2026_step_only""'
if `peak' != `base' local wl `"`wl' "`peaklab'->`lastlab'""'
hl "05b_contrib" "peak_month_is_2025m11" "(`peak' == `base')"
foreach w of local wl {
    quietly summarize total if window == "`w'", meanonly
    local tot = r(sum)
    hl "05b_contrib" "total_dUR_`w'" `tot'
    foreach k in mix rate total {
        quietly summarize `k' if window == "`w'" & group == "55p", meanonly
        hl "05b_contrib" "55p_`k'_`w'" r(mean)
    }
}

* Main chart: stacked mix + rate bars by age group, Nov 2025 -> latest
keep if window == "2025m11->`lastlab'"
quietly summarize total, meanonly
local tot : di %5.2f r(sum)
gen order = _n
label define agel 1 "16-19" 2 "20-24" 3 "25-34" 4 "35-44" 5 "45-54" 6 "55+"
label values order agel
graph bar mix rate, over(order) stack ///
    bar(1, color(gs11)) bar(2, color(navy)) yline(0, lcolor(black)) ///
    legend(order(1 "Mix: shift in group's share of the labor force," "relative to the average unemployment rate" 2 "Rate: change in group's own unemployment rate") rows(2) size(small)) ///
    ytitle("Contribution to change in U-3 (pp)") ///
    title("Who pulled U-3 down? 2025m11 to `lastlab'") ///
    subtitle("Total change: `tot' pp (sum of all bars)") ///
    note("Source: BLS CPS, seasonally adjusted." "Contribution = d(LF share) x (avg group UR - avg U-3) + avg LF share x d(group UR), midpoint weights." "A rising share lowers U-3 only if the group's unemployment rate is below average.", size(vsmall) span) ///
    ylabel(, angle(horizontal)) name(main, replace)
graph export "$FIG/05b_ur_contributions_by_age.png", replace width(1600)
restore

* ---------------------------------------------------------------
* C. Counterfactual U-3 with 55+ frozen at Nov 2025
* ---------------------------------------------------------------
gen lf_young = lf6 - lf_55p
gen ur_young = 100 * (unemp_1619 + unemp_2024 + unemp_2534 + unemp_3544 + unemp_4554) / lf_young
quietly summarize w_55p if date == `base', meanonly
local wb = r(mean)
quietly summarize urx_55p if date == `base', meanonly
local ub = r(mean)
gen ur_cf_frozen = (1 - `wb') * ur_young + `wb' * `ub'
gen ur_cf_share  = (1 - `wb') * ur_young + `wb' * urx_55p
label var ur_cf_frozen "55+ share and UR frozen at 2025m11"
label var ur_cf_share  "55+ share frozen at 2025m11 (own UR free)"
twoway (line ur6 date, lcolor(black) lwidth(medthick)) ///
       (line ur_cf_frozen date, lcolor(maroon) lpattern(dash)) ///
       (line ur_cf_share date, lcolor(navy) lpattern(shortdash)) ///
       if date >= tm(2023m1), `jl' xline(`base', lcolor(gs6)) ///
    legend(order(1 "Actual U-3" 2 "55+ share and UR frozen at Nov 2025" 3 "Only 55+ labor-force share frozen") rows(3) size(small)) ///
    title("U-3 with the 55+ group held at Nov 2025") ytitle("%") xtitle("") ///
    note("Source: BLS CPS, seasonally adjusted, rebuilt from 6 age groups." "If the lines overlap, older workers are not driving U-3.", size(vsmall) span) ///
    ylabel(, angle(horizontal)) name(main, replace)
graph export "$FIG/05c_ur_counterfactual_55p.png", replace width(1600)
foreach v in ur6 ur_cf_frozen ur_cf_share {
    quietly summarize `v' if date == `last', meanonly
    hl "05c_cf" "`v'_`lastlab'" r(mean)
}
quietly summarize ur_cf_frozen if date == `last', meanonly
local a = r(mean)
quietly summarize ur6 if date == `last', meanonly
hl "05c_cf" "cf_frozen_minus_actual" "(`a' - r(mean))"
quietly summarize ur_cf_share if date == `last', meanonly
local a = r(mean)
quietly summarize ur6 if date == `last', meanonly
hl "05c_cf" "cf_share_minus_actual" "(`a' - r(mean))"

* ---------------------------------------------------------------
* D. Unemployed by age group, indexed Nov 2025 = 100
* ---------------------------------------------------------------
gen unemp_u25 = unemp_1619 + unemp_2024
foreach v in unemp_u25 unemp_2554 unemp_55p {
    tssmooth ma ma12_`v' = `v', window(11 1 0)
    replace ma12_`v' = . if missing(L11.`v')
    foreach s in "" "ma12_" {
        quietly summarize `s'`v' if date == `base', meanonly
        gen ix_`s'`v' = 100 * `s'`v' / r(mean)
    }
    quietly summarize `v' if date == `base', meanonly
    local a = r(mean)
    quietly summarize `v' if date == `last', meanonly
    hl "05d_unemp" "d_`v'_thous_2025m11_to_`lastlab'" "(r(mean) - `a')"
}
twoway (line ix_unemp_u25 date, lcolor(dkorange)) (line ix_unemp_2554 date, lcolor(navy)) ///
       (line ix_unemp_55p date, lcolor(maroon)) if date >= tm(2024m1), ///
    `jl' yline(100, lcolor(gs12)) ///
    legend(order(1 "Under 25" 2 "25-54" 3 "55+") rows(1) size(small)) ///
    title("Unemployed people by age (Nov 2025 = 100)") ytitle("Index") xtitle("") ///
    note("Source: BLS CPS, seasonally adjusted levels.", size(vsmall) span) ///
    ylabel(, angle(horizontal)) name(main, replace)
graph export "$FIG/05d_unemployed_by_age_index.png", replace width(1600)
twoway (line ix_ma12_unemp_u25 date, lcolor(dkorange)) (line ix_ma12_unemp_2554 date, lcolor(navy)) ///
       (line ix_ma12_unemp_55p date, lcolor(maroon)) if date >= tm(2023m1), ///
    `jl' yline(100, lcolor(gs12)) ///
    legend(order(1 "Under 25" 2 "25-54" 3 "55+") rows(1) size(small)) ///
    title("Unemployed people by age, 12-month avg (Nov 2025 = 100)") ytitle("Index") xtitle("") ///
    note("Source: BLS CPS, seasonally adjusted levels, 12-month trailing averages.", size(vsmall) span) ///
    ylabel(, angle(horizontal)) name(main, replace)
graph export "$FIG/05d_unemployed_by_age_index_ma12.png", replace width(1600)

* ---------------------------------------------------------------
* E. NSA same-month split, 7 groups (55-64 vs 65+), Nov 2025 -> latest
* ---------------------------------------------------------------
global G7 1619 2024 2534 3544 4554 5564 65p
tempname pe
tempfile nsa
postfile `pe' str6 group mix rate total using `nsa'
gen nu_tot = 0
foreach g of global G7 {
    gen nw_`g' = n_lf_`g' / n_lf_sum
    gen nu_`g' = 100 * (n_lf_`g' - n_emp_`g') / n_lf_`g'
    replace nu_tot = nu_tot + nw_`g' * nu_`g'
}
quietly summarize nu_tot if date == `base', meanonly
local NU0 = r(mean)
quietly summarize nu_tot if date == `last', meanonly
local NU1 = r(mean)
foreach g of global G7 {
    foreach k in nw nu {
        quietly summarize `k'_`g' if date == `base', meanonly
        local `k'0 = r(mean)
        quietly summarize `k'_`g' if date == `last', meanonly
        local `k'1 = r(mean)
    }
    local mix  = (`nw1' - `nw0') * ((`nu0' + `nu1') / 2 - (`NU0' + `NU1') / 2)
    local rate = (`nw0' + `nw1') / 2 * (`nu1' - `nu0')
    post `pe' ("`g'") (`mix') (`rate') (`mix' + `rate')
}
postclose `pe'
preserve
use `nsa', clear
export delimited using "$TAB/05e_nsa_yoy_7groups.csv", replace
list, noobs
quietly summarize total, meanonly
hl "05e_nsa" "total_dUR_nsa_yoy" r(sum)
foreach g in 5564 65p {
    foreach k in mix rate {
        quietly summarize `k' if group == "`g'", meanonly
        hl "05e_nsa" "`g'_`k'" r(mean)
    }
}
restore

* ---------------------------------------------------------------
* F. Did each group's unemployment rate fall because people found jobs
*    or because people left the labor force?  (SA, Nov 2025 -> latest)
*    UR_g = 100 * (1 - EPOP_g / LFPR_g)
*    "start" split: employment part = EPOP change holding LFPR at its start value,
*                   exit part = the rest.
*    "shapley" split: average of both orderings, so the two parts sum exactly.
*    Rates are rebuilt from unrounded SA levels (employed, labor force) over the
*    NSA civilian population for the group, because published EPOP/LFPR are rounded
*    to 0.1 and that alone moves the 55+ rebuilt UR by about 0.3 pp.
*    Population cancels out of UR itself, so the rebuilt UR equals 100*unemp/LF exactly.
* ---------------------------------------------------------------
tempname pg
tempfile jx
gen pop_55p  = n_pop_5564 + n_pop_65p
gen pop_2554 = n_pop_2534 + n_pop_3544 + n_pop_4554
foreach g in 1619 2024 2534 3544 4554 {
    gen pop_`g' = n_pop_`g'
}
foreach g in 1619 2024 2534 3544 4554 55p 2554 {
    gen xe_`g' = 100 * emp_`g' / pop_`g'
    gen xl_`g' = 100 * lf_`g' / pop_`g'
}
postfile `pg' str8 group ur0 ur1 d_ur_published d_ur_calc emp_part_start exit_part_start ///
    emp_part_shapley exit_part_shapley d_epop d_lfpr emp_change_thous using `jx'
foreach g in 1619 2024 2534 3544 4554 55p 2554 {
    foreach k in epop lfpr ur emp xe xl {
        quietly summarize `k'_`g' if date == `base', meanonly
        local `k'0 = r(mean)
        quietly summarize `k'_`g' if date == `last', meanonly
        local `k'1 = r(mean)
    }
    local f00 = 100 * (1 - `xe0' / `xl0')
    local f10 = 100 * (1 - `xe1' / `xl0')
    local f01 = 100 * (1 - `xe0' / `xl1')
    local f11 = 100 * (1 - `xe1' / `xl1')
    local es = `f10' - `f00'
    local xs = `f11' - `f10'
    local esh = ((`f10' - `f00') + (`f11' - `f01')) / 2
    local xsh = ((`f01' - `f00') + (`f11' - `f10')) / 2
    post `pg' ("`g'") (`ur0') (`ur1') (`ur1' - `ur0') (`f11' - `f00') (`es') (`xs') ///
        (`esh') (`xsh') (`epop1' - `epop0') (`lfpr1' - `lfpr0') (`emp1' - `emp0')
}
* Did older people vacate jobs? NSA same-month employment levels, 55-64 and 65+
foreach g in 5564 65p {
    quietly summarize n_emp_`g' if date == `base', meanonly
    local e0 = r(mean)
    quietly summarize n_emp_`g' if date == `last', meanonly
    post `pg' ("`g'_nsa") (.) (.) (.) (.) (.) (.) (.) (.) (.) (.) (r(mean) - `e0')
}
postclose `pg'
preserve
use `jx', clear
format ur0-emp_change_thous %9.3f
export delimited using "$TAB/05f_ur_jobs_vs_exits.csv", replace
list, noobs abbrev(16)
foreach g in 2534 4554 55p 2554 {
    foreach k in d_ur_calc emp_part_shapley exit_part_shapley {
        quietly summarize `k' if group == "`g'", meanonly
        hl "05f_jobs_exits" "`g'_`k'" r(mean)
    }
}
foreach g in 55p 5564_nsa 65p_nsa {
    quietly summarize emp_change_thous if group == "`g'", meanonly
    hl "05f_jobs_exits" "`g'_emp_change_thous" r(mean)
}
keep if inlist(group, "1619", "2024", "2534", "3544", "4554", "55p", "2554")
gen order = _n
label define agef 1 "16-19" 2 "20-24" 3 "25-34" 4 "35-44" 5 "45-54" 6 "55+" 7 "25-54 (all prime age)"
label values order agef
graph hbar emp_part_shapley exit_part_shapley, over(order) stack ///
    bar(1, color(navy)) bar(2, color(dkorange)) yline(0, lcolor(black)) ///
    legend(order(1 "Found jobs (employment-rate change)" 2 "Left the labor force (participation change)") rows(2) size(small)) ///
    ytitle("Change in group unemployment rate, pp (negative = fell)") ///
    title("Did unemployment fall because people found jobs" "or left the labor force?", size(medium)) ///
    subtitle("Nov 2025 to `lastpretty', by age group") ///
    note("Source: BLS CPS, seasonally adjusted. UR = 1 - EPOP/LFPR, rebuilt from unrounded levels; split averages both orderings so parts sum exactly." "Group population is the NSA civilian population; January 2026 population controls are inside this window.", size(vsmall) span) ///
    ylabel(, angle(horizontal)) name(main, replace)
graph export "$FIG/05f_ur_jobs_vs_exits.png", replace width(1600)
restore

di as result "05_older_workers done."
