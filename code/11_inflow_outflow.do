*===============================================================================================
* File:      11_inflow_outflow.do
* Purpose:   H1: did U-3 fall because fewer people became unemployed, or because more people left unemployment?
* Inputs:    data/clean/bls_monthly.dta (BLS labor force status flows)
* Outputs:   output/tables/11a-11c, 11_headline.csv; figures 11_*
* Supports:  Finding F18; post flows numbers (0.85% vs 0.99% E to U, 24.6% vs 27.4% job-finding)
*            Post: Substack, Dec 9, 2026 ("Spent a Tuesday Night Trying to Prove Justin Wolfers Wrong")
* Author:    Travis A. Tatman
* Date:      Dec 9, 2026
*===============================================================================================
*
* Data: BLS CPS labor force status flows (seasonally adjusted, thousands), from
*       data/clean/bls_monthly.dta (built by 01_import.do). No API calls.
*
* Method
*  A. Flow accounting. Monthly inflows to U (E->U + N->U) vs outflows (U->E + U->N),
*     summed over the 12 months Dec 2025 - Nov 2026 (= transitions Nov 2025 -> Nov 2026).
*     Flows for Oct and Nov 2025 do not exist (Oct 2025 CPS not collected), so the
*     Dec 2025 flow is measured against the Nov 2025 stock as BLS publishes it.
*     Published flows do not add up to level changes (margin adjustment for people
*     entering/leaving the population, "other" flows, seasonal adjustment), so the
*     residual (actual dU minus implied dU) is reported.
*  B. Shimer-style steady state. Monthly transition probabilities
*        pEU = f_eu / L.emp   pEN = f_en / L.emp
*        pUE = f_ue / L.unemp pUN = f_un / L.unemp
*        pNE = f_ne / L.nilf  pNU = f_nu / L.nilf
*     form a 3-state Markov matrix; its stationary distribution gives the steady-state
*     unemployment rate u* = U/(E+U). Rates are averaged over a window first, then u*
*     is computed. The change in u* between a base and an end window is split across
*     the six rates with an exact Shapley decomposition (all 720 orderings, computed
*     from the 64 subsets), so the six contributions sum exactly to du*.
*       Grouping: lower inflows = EU + NU; finding jobs = UE; exits to N = UN;
*                 participation margins = EN + NE.
*     Windows: main  base = 2025 H2 months available (2025m6-m9, 2025m12)
*                    end  = 2026m6 - 2026m11
*              alt   base = Dec 2024 - Nov 2025 (months available)
*                    end  = Dec 2025 - Nov 2026
*  C. Benchmark: each rate in the 2017-19 months with U-3 in [3.8, 4.2] and all of
*     2017-19, vs 2026m6-m11.
*
* Standalone: sets its own globals if run on its own (not yet in 00_master.do).
* Headline numbers go to output/tables/11_headline.csv.

version 17
set more off
if "$PROJ" == "" {
    capture confirm file "code/series.csv"
    if _rc capture cd ".."
    capture confirm file "code/series.csv"
    if _rc {
        di as error "Run this from the project root (the folder that holds code/)."
        exit 601
    }
    global PROJ "`c(pwd)'"
    global CLEAN "$PROJ/data/clean"
    global FIG  "$PROJ/output/figures"
    global TAB  "$PROJ/output/tables"
    set scheme s1color
}
capture adopath + "$PROJ/code"
global CURRENT_DO "11_inflow_outflow.do"

* local headline writer (does not touch headline_results.csv)
capture program drop hl11
program define hl11
    args item value
    tempname fh
    file open `fh' using "$TAB/11_headline.csv", write append
    file write `fh' `"11,`item',"' %12.5f (`value') _n
    file close `fh'
    di as result "11 | `item' = " %9.4f (`value')
end
tempname h0
file open `h0' using "$TAB/11_headline.csv", write replace
file write `h0' "section,item,value" _n
file close `h0'

use "$CLEAN/bls_monthly.dta", clear
tsset date

* ---------------------------------------------------------------------------
* Transition probabilities (percent of the origin stock last month)
* ---------------------------------------------------------------------------
gen double pEU = f_eu / L.emp
gen double pEN = f_en / L.emp
gen double pUE = f_ue / L.unemp
gen double pUN = f_un / L.unemp
gen double pNE = f_ne / L.nilf
gen double pNU = f_nu / L.nilf
label variable pEU "E->U rate (share of employed)"
label variable pEN "E->N rate (share of employed)"
label variable pUE "U->E rate, job-finding (share of unemployed)"
label variable pUN "U->N rate, leaving the labor force (share of unemployed)"
label variable pNE "N->E rate (share of NILF)"
label variable pNU "N->U rate (share of NILF)"

* Mata: steady-state u* from six rates, and an exact Shapley decomposition
capture mata mata drop ustar() shapley6()
mata:
real scalar ustar(real rowvector r)
{
    // r = (pEU, pEN, pUE, pUN, pNE, pNU)
    real matrix P, A
    real colvector b, pi
    P = (1 - r[1] - r[2], r[1], r[2] \
         r[3], 1 - r[3] - r[4], r[4] \
         r[5], r[6], 1 - r[5] - r[6])
    A = P' - I(3)
    A[3, .] = (1, 1, 1)
    b = (0 \ 0 \ 1)
    pi = lusolve(A, b)
    return(100 * pi[2] / (pi[1] + pi[2]))
}
real rowvector shapley6(real rowvector r0, real rowvector r1)
{
    real scalar n, s, i, k, cnt, w
    real rowvector phi, rs, rsi
    n = 6
    phi = J(1, n, 0)
    for (s = 0; s < 2^n; s++) {
        cnt = 0
        rs = r0
        for (k = 1; k <= n; k++) {
            if (mod(floor(s / 2^(k - 1)), 2) == 1) {
                rs[k] = r1[k]
                cnt++
            }
        }
        for (i = 1; i <= n; i++) {
            if (mod(floor(s / 2^(i - 1)), 2) == 0) {
                rsi = rs
                rsi[i] = r1[i]
                w = factorial(cnt) * factorial(n - cnt - 1) / factorial(n)
                phi[i] = phi[i] + w * (ustar(rsi) - ustar(rs))
            }
        }
    }
    return(phi)
}
end

* monthly u* (on 3-month averages of each rate, to cut noise)
foreach v in pEU pEN pUE pUN pNE pNU {
    gen double `v'_ma3 = (`v' + L.`v' + L2.`v') / 3
}
gen double ustar = .
gen double ustar_ma3 = .
mata:
X  = st_data(., ("pEU","pEN","pUE","pUN","pNE","pNU"))
X3 = st_data(., ("pEU_ma3","pEN_ma3","pUE_ma3","pUN_ma3","pNE_ma3","pNU_ma3"))
u1 = J(rows(X), 1, .)
u3 = J(rows(X), 1, .)
for (t = 1; t <= rows(X); t++) {
    if (!hasmissing(X[t, .]))  u1[t] = ustar(X[t, .])
    if (!hasmissing(X3[t, .])) u3[t] = ustar(X3[t, .])
}
st_store(., "ustar", u1)
st_store(., "ustar_ma3", u3)
end
label variable ustar "Steady-state unemployment rate u* (%)"
label variable ustar_ma3 "Steady-state u* from 3-month avg rates (%)"

* does u* track U-3?
quietly correlate ustar_ma3 ur if date >= tm(2000m4)
local rho = r(rho)
gen double gap = ustar_ma3 - ur
quietly summarize gap if date >= tm(2000m4)
local gapmean = r(mean)
local gapsd = r(sd)
di as txt "u* (3-mo) vs U-3, 2000-2026: corr = " %5.3f `rho' ", mean gap = " %5.2f `gapmean' " pp (sd " %4.2f `gapsd' ")"
hl11 ustar_ur_corr `rho'
hl11 ustar_ur_meangap `gapmean'

* ---------------------------------------------------------------------------
* A. Flow accounting, Dec 2025 - Nov 2026
* ---------------------------------------------------------------------------
gen double inflow  = f_eu + f_nu
gen double outflow = f_ue + f_un
gen double netflow = inflow - outflow
gen byte winA = inrange(date, tm(2025m12), tm(2026m11)) & !missing(netflow)
quietly count if winA
local nA = r(N)
foreach v in f_eu f_nu f_ue f_un inflow outflow netflow {
    quietly summarize `v' if winA
    local sum_`v' = r(sum)
    local avg_`v' = r(mean)
}
quietly summarize unemp if date == tm(2025m11)
local u0 = r(mean)
quietly summarize unemp if date == tm(2026m11)
local u1 = r(mean)
local dU = `u1' - `u0'
local resid = `dU' - `sum_netflow'
di as txt _n "A. Flow accounting, Dec 2025 - Nov 2026 (`nA' months; thousands)"
di as txt "   inflows  E->U " %8.0f `sum_f_eu' "  N->U " %8.0f `sum_f_nu' "  total " %8.0f `sum_inflow'
di as txt "   outflows U->E " %8.0f `sum_f_ue' "  U->N " %8.0f `sum_f_un' "  total " %8.0f `sum_outflow'
di as txt "   implied dU " %8.0f `sum_netflow' "   actual dU (Nov25->Nov26) " %8.0f `dU' "   residual " %8.0f `resid'
hl11 A_months `nA'
foreach v in f_eu f_nu f_ue f_un inflow outflow netflow {
    hl11 A_sum_`v' `sum_`v''
    hl11 A_avg_`v' `avg_`v''
}
hl11 A_actual_dU `dU'
hl11 A_residual `resid'

* monthly table + cumulative
preserve
keep if winA
gen double cum_in  = sum(inflow)
gen double cum_out = sum(outflow)
gen double cum_net = sum(netflow)
gen str7 mon = string(date, "%tm")
keep mon f_eu f_nu f_ue f_un inflow outflow netflow cum_in cum_out cum_net unemp
order mon
export delimited using "$TAB/11a_flow_accounting.csv", replace
list mon f_eu f_nu f_ue f_un inflow outflow netflow cum_net unemp, noobs sep(0) abbrev(10)
restore

* same months a year earlier and 2017-19 averages (monthly flow levels), for scale
foreach w in y1 base1719 {
    if "`w'" == "y1"       gen byte w_`w' = inrange(date, tm(2024m12), tm(2025m11)) & !missing(netflow)
    if "`w'" == "base1719" gen byte w_`w' = inrange(date, tm(2017m1), tm(2019m12)) & !missing(netflow)
    foreach v in f_eu f_nu f_ue f_un inflow outflow {
        quietly summarize `v' if w_`w'
        hl11 A_avg_`v'_`w' r(mean)
    }
}

* ---------------------------------------------------------------------------
* B. Steady-state decomposition (Shapley over six rates)
* ---------------------------------------------------------------------------
gen byte b_main = inlist(date, tm(2025m6), tm(2025m7), tm(2025m8), tm(2025m9), tm(2025m12))
gen byte e_main = inrange(date, tm(2026m6), tm(2026m11))
gen byte b_alt  = inrange(date, tm(2024m12), tm(2025m11))
gen byte e_alt  = inrange(date, tm(2025m12), tm(2026m11))
* "nov": closest Nov-to-Nov comparison to 08 (flows missing Oct-Nov 2025): Aug, Sep, Dec 2025 vs Sep-Nov 2026
gen byte b_nov  = inlist(date, tm(2025m8), tm(2025m9), tm(2025m12))
gen byte e_nov  = inrange(date, tm(2026m9), tm(2026m11))

tempname R
postfile `R' str6 window str4 rate double(base endv contrib) using "$TAB/11b_tmp.dta", replace
foreach w in main alt nov {
    local r0 ""
    local r1 ""
    foreach v in pEU pEN pUE pUN pNE pNU {
        quietly summarize `v' if b_`w' & !missing(pEU, pEN, pUE, pUN, pNE, pNU)
        local b_`v' = r(mean)
        local nb = r(N)
        quietly summarize `v' if e_`w' & !missing(pEU, pEN, pUE, pUN, pNE, pNU)
        local e_`v' = r(mean)
        local ne = r(N)
        local r0 "`r0' `b_`v''"
        local r1 "`r1' `e_`v''"
    }
    quietly summarize ur if b_`w' & !missing(pEU)
    local urb = r(mean)
    quietly summarize ur if e_`w' & !missing(pEU)
    local ure = r(mean)
    mata: r0 = strtoreal(tokens("`r0'")); r1 = strtoreal(tokens("`r1'"))
    mata: st_numscalar("us0", ustar(r0)); st_numscalar("us1", ustar(r1))
    mata: phi = shapley6(r0, r1); st_matrix("PHI", phi)
    local du = us1 - us0
    local sphi = PHI[1,1] + PHI[1,2] + PHI[1,3] + PHI[1,4] + PHI[1,5] + PHI[1,6]
    assert abs(`sphi' - `du') < 1e-9
    di as txt _n "B. `w' window: base n=`nb', end n=`ne' months"
    di as txt "   u* " %6.3f us0 " -> " %6.3f us1 "  (du* = " %6.3f `du' ");  actual U-3 avg " %5.2f `urb' " -> " %5.2f `ure' " (dU = " %6.3f (`ure' - `urb') ")"
    local i = 0
    foreach v in pEU pEN pUE pUN pNE pNU {
        local ++i
        local nm = substr("`v'", 2, 2)
        di as txt "   " %-3s "`nm'" "  base " %7.4f `b_`v'' "  end " %7.4f `e_`v'' "  contribution " %7.3f PHI[1,`i'] " pp"
        post `R' ("`w'") ("`nm'") (`b_`v'') (`e_`v'') (PHI[1,`i'])
        hl11 B_`w'_contrib_`nm' PHI[1,`i']
        hl11 B_`w'_base_`nm' `b_`v''
        hl11 B_`w'_end_`nm' `e_`v''
    }
    local inflows = PHI[1,1] + PHI[1,6]
    local jobs    = PHI[1,3]
    local exits   = PHI[1,4]
    local partic  = PHI[1,2] + PHI[1,5]
    di as txt "   grouped: lower inflows (EU+NU) " %6.3f `inflows' "  finding jobs (UE) " %6.3f `jobs' ///
        "  exits to N (UN) " %6.3f `exits' "  participation margins (EN+NE) " %6.3f `partic'
    foreach g in inflows jobs exits partic {
        hl11 B_`w'_group_`g' ``g''
        local sh = ``g'' / `du'
        hl11 B_`w'_share_`g' `sh'
    }
    hl11 B_`w'_ustar_base us0
    hl11 B_`w'_ustar_end us1
    hl11 B_`w'_dustar `du'
    hl11 B_`w'_ur_base `urb'
    hl11 B_`w'_ur_end `ure'
    local du_`w' = `du'
    local dur_`w' = `ure' - `urb'
    local us0_`w' = us0
    local us1_`w' = us1
}
postclose `R'
preserve
use "$TAB/11b_tmp.dta", clear
export delimited using "$TAB/11b_ustar_decomp.csv", replace
restore
erase "$TAB/11b_tmp.dta"

* ---------------------------------------------------------------------------
* C. Benchmark rates vs 2017-19
* ---------------------------------------------------------------------------
gen byte c_4pct = inrange(date, tm(2017m1), tm(2019m12)) & inrange(ur, 3.8, 4.2)
gen byte c_all  = inrange(date, tm(2017m1), tm(2019m12))
tempname C
postfile `C' str4 rate double(m1719_4pct m1719_all now_2026h2 diff_vs_4pct) using "$TAB/11c_tmp.dta", replace
foreach v in pEU pEN pUE pUN pNE pNU {
    quietly summarize `v' if c_4pct
    local a = r(mean)
    quietly summarize `v' if c_all
    local b = r(mean)
    quietly summarize `v' if e_main
    local c = r(mean)
    local nm = substr("`v'", 2, 2)
    post `C' ("`nm'") (100*`a') (100*`b') (100*`c') (100*(`c'-`a'))
    hl11 C_`nm'_1719_4pct (100*`a')
    hl11 C_`nm'_2026h2 (100*`c')
}
postclose `C'
preserve
use "$TAB/11c_tmp.dta", clear
format m1719_4pct m1719_all now_2026h2 diff_vs_4pct %8.3f
di as txt _n "C. Monthly transition rates, % of origin stock"
list, noobs sep(0) abbrev(14)
export delimited using "$TAB/11c_rates_vs_2017_19.csv", replace
restore
erase "$TAB/11c_tmp.dta"

* ---------------------------------------------------------------------------
* D. Charts
* ---------------------------------------------------------------------------
foreach v in pEU pNU pUE pUN {
    gen double `v'_pct = 100 * `v'_ma3 if !inrange(date, tm(2020m3), tm(2021m3))
    quietly summarize `v' if c_all
    local avg_`v' = 100 * r(mean)
}
local jan = "`=tm(2025m1)' `=tm(2026m1)'"
local src "Source: BLS CPS labor force status flows, SA. 3-month averages. Dashed lines: 2017-19 averages. Mar 2020-Mar 2021 omitted (pandemic). Oct-Nov 2025 flows missing (shutdown)."

twoway (line pEU_pct date, lcolor("31 73 125") lwidth(medthick)) ///
       (line pNU_pct date, lcolor("196 80 80") lwidth(medthick)) ///
       if date >= tm(2015m1), ///
       yline(`avg_pEU', lpattern(dash) lcolor("31 73 125%60")) ///
       yline(`avg_pNU', lpattern(dash) lcolor("196 80 80%60")) ///
       title("Inflows: becoming unemployed", size(medium)) ///
       ytitle("% per month") xtitle("") ylabel(, angle(horizontal) format(%3.1f)) ///
       legend(order(1 "Employed -> unemployed (% of employed)" 2 "Not in LF -> unemployed (% of NILF)") ///
              rows(2) size(small) region(lcolor(none))) ///
       name(g_in, replace) nodraw
twoway (line pUE_pct date, lcolor("31 73 125") lwidth(medthick)) ///
       (line pUN_pct date, lcolor("196 80 80") lwidth(medthick)) ///
       if date >= tm(2015m1), ///
       yline(`avg_pUE', lpattern(dash) lcolor("31 73 125%60")) ///
       yline(`avg_pUN', lpattern(dash) lcolor("196 80 80%60")) ///
       title("Outflows: leaving unemployment", size(medium)) ///
       ytitle("% of unemployed per month") xtitle("") ylabel(, angle(horizontal)) ///
       legend(order(1 "Found a job (U -> E)" 2 "Left the labor force (U -> N)") ///
              rows(2) size(small) region(lcolor(none))) ///
       name(g_out, replace) nodraw
graph combine g_in g_out, cols(2) ysize(4.5) xsize(9) ///
    title("Fewer people becoming unemployed, or more finding jobs?") ///
    note("`src'", size(vsmall)) name(main, replace)
savefig 11_inflow_outflow_rates, caption("CPS flow rates 2015-2026: inflows to U (E->U, N->U) and outflows (U->E, U->N) vs 2017-19") tags(flows) star

* decomposition bar chart (main window)
preserve
import delimited using "$TAB/11b_ustar_decomp.csv", clear
keep if window == "main"
gen str40 lab = ""
replace lab = "Job -> unemployed (layoffs, quits)" if rate == "EU"
replace lab = "Out of LF -> unemployed (entrants)" if rate == "NU"
replace lab = "Unemployed -> job (job-finding)" if rate == "UE"
replace lab = "Unemployed -> out of LF (leaving)" if rate == "UN"
replace lab = "Job -> out of LF" if rate == "EN"
replace lab = "Out of LF -> job" if rate == "NE"
gen ord = .
replace ord = 1 if rate == "EU"
replace ord = 2 if rate == "NU"
replace ord = 3 if rate == "UE"
replace ord = 4 if rate == "UN"
replace ord = 5 if rate == "EN"
replace ord = 6 if rate == "NE"
gen double c = contrib
gen str8 clab = string(c, "%5.2f")
gen pos = cond(c < 0, 9, 3)
forvalues k = 1/6 {
    quietly levelsof lab if ord == `k', local(L) clean
    label define ordlab `k' "`L'", modify
}
label values ord ordlab
local du : di %5.2f `du_main'
local dur : di %5.2f `dur_main'
local u0 : di %4.2f `us0_main'
local u1 : di %4.2f `us1_main'
twoway (bar c ord if c < 0, horizontal barwidth(0.6) color("31 73 125")) ///
       (bar c ord if c >= 0, horizontal barwidth(0.6) color("196 80 80")) ///
       (scatter ord c if c < 0, msymbol(none) mlabel(clab) mlabpos(9) mlabcolor(black)) ///
       (scatter ord c if c >= 0, msymbol(none) mlabel(clab) mlabpos(3) mlabcolor(black)), ///
       ylabel(1(1)6, valuelabel angle(horizontal) noticks labsize(small)) yscale(reverse) ytitle("") ///
       xline(0, lcolor(black)) xtitle("Contribution to change in steady-state unemployment (pp)") ///
       xscale(range(-0.5 0.3)) xlabel(-0.4(0.2)0.2, format(%3.1f)) legend(off) xsize(9) ysize(5.5) ///
       title("Fewer people becoming unemployed, or more finding jobs?", size(medium)) ///
       subtitle("Change in steady-state U-3, 2025 H2 to Jun-Nov 2026: `u0'% -> `u1'% (`du' pp)", size(small)) ///
       note("Source: BLS CPS labor force status flows, SA. Steady-state u* from the six monthly transition rates," ///
            "averaged over each window; exact Shapley decomposition (contributions sum to du*)." ///
            "Base = 2025m6-m9 + 2025m12 (Oct-Nov 2025 flows missing); end = 2026m6-m11. Actual U-3 avg change: `dur' pp." ///
            "Blue lowered unemployment, red raised it.", size(vsmall)) ///
       name(main, replace)
savefig 11_ustar_decomp, caption("Shapley decomposition of change in steady-state U-3 by flow rate, 2025H2 to Jun-Nov 2026") tags(flows) star
restore

di as txt _n "11_inflow_outflow.do finished."
