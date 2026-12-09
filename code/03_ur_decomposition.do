*===============================================================================================
* File:      03_ur_decomposition.do
* Purpose:   Test whether aging or retirement lowered U-3: age-mix composition, exit flows, participation counterfactual.
* Inputs:    data/clean/bls_monthly.dta
* Outputs:   output/tables/03_ur_series.csv, 03a_ur_composition.csv; figures 03a-03c
* Supports:  Findings F5-F6
*            Post: Substack, Dec 9, 2026 ("Spent a Tuesday Night Trying to Prove Justin Wolfers Wrong")
* Author:    Travis A. Tatman
* Date:      Dec 8, 2026
*===============================================================================================
*  (a) Composition: older workers have low unemployment rates, so a labor
*      force tilting older lowers U-3 mechanically.
*  (b) Flows: did unemployment fall through hires (U->E) or exits (U->N)?
*  (c) Counterfactual U-3 if participation had held at a base period.
use "$CLEAN/bls_monthly.dta", clear
summarize date, meanonly
local last = r(max)
local lastlab : di %tm `last'

* ---------------------------------------------------------------
* (a) UR = sum_g w_g * UR_g, w_g = LF_g / sum LF_g (6 SA groups)
* ---------------------------------------------------------------
global G6 1619 2024 2534 3544 4554 55p
egen lf6 = rowtotal(lf_1619 lf_2024 lf_2534 lf_3544 lf_4554 lf_55p)
foreach g of global G6 {
    gen w_`g' = lf_`g' / lf6
}
gen ur6 = 0
foreach g of global G6 {
    replace ur6 = ur6 + w_`g' * 100 * unemp_`g' / lf_`g'
    gen urx_`g' = 100 * unemp_`g' / lf_`g'
}
label var ur6 "U-3 rebuilt from 6 age groups"

* Fixed-weight U-3: 2019 labor force age mix
foreach g of global G6 {
    summarize w_`g' if year == 2019, meanonly
    local w19_`g' = r(mean)
}
gen ur_fixed2019 = 0
foreach g of global G6 {
    replace ur_fixed2019 = ur_fixed2019 + `w19_`g'' * urx_`g'
}
label var ur_fixed2019 "U-3 holding 2019 labor-force age mix"

capture program drop urss
program define urss, rclass
    args t0 t1
    local comp 0
    local within 0
    foreach g of global G6 {
        foreach k in w urx {
            quietly summarize `k'_`g' if date == `t0', meanonly
            local `k'0 = r(mean)
            quietly summarize `k'_`g' if date == `t1', meanonly
            local `k'1 = r(mean)
        }
        local comp   = `comp'   + (`w1' - `w0') * (`urx0' + `urx1') / 2
        local within = `within' + (`w0' + `w1') / 2 * (`urx1' - `urx0')
    }
    quietly summarize ur6 if date == `t0', meanonly
    local u0 = r(mean)
    quietly summarize ur6 if date == `t1', meanonly
    return scalar total = r(mean) - `u0'
    return scalar comp = `comp'
    return scalar within = `within'
end

* Peak U-3 since Jan 2025
summarize ur if date >= tm(2025m1), meanonly
local pk = r(max)
summarize date if date >= tm(2025m1) & ur == `pk', meanonly
local tpk = r(min)
local pklab : di %tm `tpk'

tempname pu
postfile `pu' str40 window d_ur_total d_composition d_within ///
    using "$TAB/03a_ur_composition.dta", replace
local wl "`=`last'-1' `=`last'-12'"
if !inlist(`tpk', `last'-1, `last'-12) local wl "`wl' `tpk'"
di "Peak U-3 since 2025m1: `pk' in `pklab'"
foreach t0 in `wl' `=tm(2023m11)' `=tm(2019m11)' {
    local lab0 : di %tm `t0'
    urss `t0' `last'
    post `pu' ("`lab0' -> `lastlab'") (r(total)) (r(comp)) (r(within))
    hl "03a U-3 composition `lab0' -> `lastlab'" "d_total pp" r(total)
    hl "03a U-3 composition `lab0' -> `lastlab'" "d_composition (aging) pp" r(comp)
    hl "03a U-3 composition `lab0' -> `lastlab'" "d_within pp" r(within)
}
postclose `pu'
preserve
use "$TAB/03a_ur_composition.dta", clear
format d_* %7.3f
list, sep(0) noobs abbreviate(20)
export delimited using "$TAB/03a_ur_composition.csv", replace
erase "$TAB/03a_ur_composition.dta"
restore

twoway (tsline ur if date >= tm(2015m1), lcolor(black)) ///
       (tsline ur_fixed2019 if date >= tm(2015m1), lcolor(gs9) lpattern(dash)), ///
    title("Unemployment rate: actual vs 2019 age mix") ///
    subtitle("Dashed = age-specific rates weighted by 2019 labor-force shares") ///
    ytitle("Percent") xtitle("") legend(order(1 "U-3 actual" 2 "U-3 at 2019 age mix") rows(1)) ///
    note("6 SA age groups (16-19, 20-24, 25-34, 35-44, 45-54, 55+). Source: BLS CPS.")
graph export "$FIG/03a_ur_fixed_age_mix.png", replace width(1800)

* ---------------------------------------------------------------
* (b) Flow accounting for unemployment
* ---------------------------------------------------------------
gen u_in  = f_eu + f_nu
gen u_out = f_ue + f_un
gen d_unemp = D.unemp
foreach k in 1 6 {
    local t0 = `last' - `k' + 1
    foreach v in u_in u_out f_ue f_un f_eu f_nu d_unemp {
        quietly summarize `v' if inrange(date, `t0', `last')
        local s_`v' = r(sum)
    }
    local net = `s_u_in' - `s_u_out'
    local sh_n = `s_f_un' / `s_u_out'
    hl "03b flows last `k' month(s) to `lastlab' (thous)" "inflows E->U + N->U" `s_u_in'
    hl "03b flows last `k' month(s) to `lastlab' (thous)" "outflows U->E + U->N" `s_u_out'
    hl "03b flows last `k' month(s) to `lastlab' (thous)" "U->E" `s_f_ue'
    hl "03b flows last `k' month(s) to `lastlab' (thous)" "U->N" `s_f_un'
    hl "03b flows last `k' month(s) to `lastlab' (thous)" "net flow-implied change in U" `net'
    hl "03b flows last `k' month(s) to `lastlab' (thous)" "actual change in U level" `s_d_unemp'
    hl "03b flows last `k' month(s) to `lastlab'" "share of U outflows going to N" `sh_n'
}

* Where does the current month sit in history?
foreach v in ratio_un_ue exitn_rate jf_rate ma3_ratio_un_ue ma3_exitn_rate ma3_jf_rate {
    quietly summarize `v' if date == `last', meanonly
    local cur = r(mean)
    quietly count if !missing(`v') & date <= `last'
    local n = r(N)
    quietly count if !missing(`v') & `v' <= `cur' & date <= `last'
    local pct = 100 * r(N) / `n'
    quietly summarize `v' if inrange(year, 2018, 2019), meanonly
    local m1819 = r(mean)
    hl "03b `v'" "latest" `cur'
    hl "03b `v'" "percentile vs 2000-latest" `pct'
    hl "03b `v'" "mean 2018-2019" `m1819'
}

twoway (tsline ma3_ratio_un_ue if date >= tm(2000m1), lcolor(black)), ///
    yline(1, lcolor(gs10) lpattern(dash)) ///
    title("Unemployed leaving the labor force per unemployed person hired") ///
    subtitle("U->N flow / U->E flow, 3-month average. Above 1 = more exits than hires") ///
    ytitle("Ratio") xtitle("") note("BLS labor force status flows (LNS17900000 / LNS17100000).")
graph export "$FIG/03b_ratio_un_ue.png", replace width(1800)

twoway (tsline ma3_jf_rate if date >= tm(2000m1), lcolor(black)) ///
       (tsline ma3_exitn_rate if date >= tm(2000m1), lcolor(gs9) lpattern(dash)), ///
    title("Monthly exits from unemployment, % of last month's unemployed") ///
    ytitle("Percent") xtitle("") legend(order(1 "To a job (U->E)" 2 "Out of labor force (U->N)") rows(1)) ///
    note("3-month averages. BLS labor force status flows.")
graph export "$FIG/03b_exit_rates.png", replace width(1800)

* ---------------------------------------------------------------
* (c) Counterfactual U-3 if age-specific participation had held
*     missing_t = sum_g pop_g(t) * (LFPR_g(base) - LFPR_g(t)) / 100
*     using 12-month averages on both ends (NSA, seasonality-free).
*     Counting every missing participant as unemployed = upper bound.
* ---------------------------------------------------------------
global G7 1619 2024 2534 3544 4554 5564 65p
foreach base in 2023m12 2025m1 {
    local tb = tm(`base')
    local tag = subinstr("`base'", "m", "_", .)
    gen miss_`tag' = 0
    foreach g of global G7 {
        quietly summarize ma12_np_`g' if date == `tb', meanonly
        replace miss_`tag' = miss_`tag' + n_pop_`g' * (r(mean) - ma12_np_`g') / 100
    }
    gen ur_cf_`tag' = 100 * (unemp + miss_`tag') / (lf + miss_`tag') if date >= `tb'
    * Prime-age-only and narrow version: only the rise in "want a job" counted
    quietly summarize nilf_want if inrange(date, `tb' - 11, `tb'), meanonly
    gen ur_want_`tag' = 100 * (unemp + (nilf_want - r(mean))) / (lf + (nilf_want - r(mean))) if date >= `tb'
}
label var ur_cf_2023_12 "U-3 if age-specific LFPR stayed at 2023 avg (all missing = unemployed)"
label var ur_cf_2025_1  "U-3 if age-specific LFPR stayed at Feb24-Jan25 avg"
label var ur_want_2023_12 "U-3 counting rise in NILF-want-a-job since 2023 as unemployed"
label var ur_want_2025_1  "U-3 counting rise in NILF-want-a-job since Feb24-Jan25 as unemployed"
foreach v in miss_2023_12 miss_2025_1 ur_cf_2023_12 ur_cf_2025_1 ur_want_2023_12 ur_want_2025_1 {
    quietly summarize `v' if date == `last', meanonly
    hl "03c counterfactual at `lastlab'" "`v'" r(mean)
}
quietly summarize ur if date == `last', meanonly
hl "03c counterfactual at `lastlab'" "ur actual" r(mean)

twoway (tsline ur if date >= tm(2023m1), lcolor(black)) ///
       (tsline ur_cf_2023_12 if date >= tm(2023m1), lcolor(gs6) lpattern(dash)) ///
       (tsline ur_cf_2025_1 if date >= tm(2023m1), lcolor(gs10) lpattern(shortdash)) ///
       (tsline ur_want_2023_12 if date >= tm(2023m1), lcolor(gs8) lpattern(dot)), ///
    title("Unemployment rate vs participation counterfactuals") ///
    subtitle("Missing participants counted as unemployed (upper bound)") ///
    ytitle("Percent") xtitle("") ///
    legend(order(1 "U-3 actual" 2 "Age-specific LFPR held at 2023" 3 "Held at Feb24-Jan25" 4 "Rise in want-a-job since 2023 counted") cols(2) size(small)) ///
    note("Missing participants exclude pure aging: each age group keeps its own base-period rate.")
graph export "$FIG/03c_ur_counterfactual.png", replace width(1800)

keep date ur ur6 ur_fixed2019 ur_cf_* ur_want_* miss_* ratio_un_ue jf_rate exitn_rate
keep if date >= tm(2015m1)
export delimited using "$TAB/03_ur_series.csv", replace
