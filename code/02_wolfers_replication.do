*===============================================================================================
* File:      02_wolfers_replication.do
* Purpose:   Reconstruct and test Wolfers' Dec 2026 claims (flat prime-age employment, composition-driven participation decline).
* Inputs:    data/clean/bls_monthly.dta
* Outputs:   output/tables/02b-02d_*.csv; figures 02a, 02d, 02e
* Supports:  Findings F1-F4; post Chart 1 (prime-age employment ~80.7%)
*            Post: Substack, Dec 9, 2026 ("Spent a Tuesday Night Trying to Prove Justin Wolfers Wrong")
* Author:    Travis A. Tatman
* Date:      Dec 8, 2026
*===============================================================================================
*  Claim 1: prime-age (25-54) EPOP flat since 2023
*  Claim 2: within-group employment/participation rates mostly flat
*  Claim 3: the 16+ participation decline is mostly demographic composition
use "$CLEAN/bls_monthly.dta", clear
summarize date, meanonly
local last = r(max)
local lastlab : di %tm `last'
di "Latest month: `lastlab'"

* ---------------------------------------------------------------
* (a) Prime-age EPOP: figure + trend test since 2023m1
* ---------------------------------------------------------------
twoway (tsline epop_2554 if date >= tm(2000m1), lcolor(black) lwidth(medthin)), ///
    xline(`=tm(2023m1)', lpattern(dash) lcolor(gs8)) ///
    title("Prime-age (25-54) employment-population ratio") ///
    subtitle("BLS LNS12300060, seasonally adjusted. Dashed line = Jan 2023") ///
    ytitle("Percent") xtitle("") note("Source: BLS CPS via BLS API. Oct 2025 not collected (shutdown).")
graph export "$FIG/02a_prime_age_epop.png", replace width(1800)

gen t_yrs = (date - tm(2023m1)) / 12
newey epop_2554 t_yrs if date >= tm(2023m1), lag(6) force
local b  = _b[t_yrs]
local lo = _b[t_yrs] - invttail(e(df_r), 0.025) * _se[t_yrs]
local hi = _b[t_yrs] + invttail(e(df_r), 0.025) * _se[t_yrs]
hl "02a prime-age EPOP trend since 2023m1" "slope pp per year" `b'
hl "02a prime-age EPOP trend since 2023m1" "95% CI low (Newey-West lag 6)" `lo'
hl "02a prime-age EPOP trend since 2023m1" "95% CI high" `hi'

* Same test on the last 24 months only (is it bending lately?)
newey epop_2554 t_yrs if date > `last' - 24, lag(6) force
hl "02a prime-age EPOP trend last 24 months" "slope pp per year" _b[t_yrs]
hl "02a prime-age EPOP trend last 24 months" "SE" _se[t_yrs]

summarize epop_2554 if year == 2023, meanonly
local m23 = r(mean)
summarize epop_2554 if date > `last' - 12, meanonly
local m12 = r(mean)
hl "02a prime-age EPOP" "mean 2023" `m23'
hl "02a prime-age EPOP" "mean last 12 months" `m12'
local dd = `m12' - `m23'
hl "02a prime-age EPOP" "difference (pp)" `dd'
summarize epop_2554 if inrange(year, 2018, 2019), meanonly
hl "02a prime-age EPOP" "mean 2018-2019" r(mean)

* Same pair of tests for prime-age LFPR
newey lfpr_2554 t_yrs if date >= tm(2023m1), lag(6) force
hl "02a prime-age LFPR trend since 2023m1" "slope pp per year" _b[t_yrs]
hl "02a prime-age LFPR trend since 2023m1" "SE" _se[t_yrs]

* ---------------------------------------------------------------
* (b) Rates by age group at Nov 2023, Nov 2025, latest
* ---------------------------------------------------------------
local d1 = tm(2023m11)
local d2 = tm(2025m11)
local d3 = `last'
tempname pf
postfile `pf' str14 group str30 measure v_nov2023 v_nov2025 v_latest d_latest_vs_2023 d_latest_vs_2025 ///
    using "$TAB/02b_rates_by_age.dta", replace
foreach g in 1619 2024 2534 3544 4554 2554 2554m 2554w 55p {
    foreach m in epop lfpr {
        capture confirm variable `m'_`g'
        if _rc continue
        local a = `m'_`g'[`=`d1'-tm(2000m1)+1']
        local b = `m'_`g'[`=`d2'-tm(2000m1)+1']
        local c = `m'_`g'[`=`d3'-tm(2000m1)+1']
        post `pf' ("`g'") ("`m' SA") (`a') (`b') (`c') (`c'-`a') (`c'-`b')
    }
}
foreach m in epop lfpr {
    local a = `m'[`=`d1'-tm(2000m1)+1']
    local b = `m'[`=`d2'-tm(2000m1)+1']
    local c = `m'[`=`d3'-tm(2000m1)+1']
    post `pf' ("16+") ("`m' SA") (`a') (`b') (`c') (`c'-`a') (`c'-`b')
}
foreach g in 5564 65p {
    foreach m in ne np {
        local nm = cond("`m'"=="ne", "epop 12-mo avg NSA", "lfpr 12-mo avg NSA")
        local a = ma12_`m'_`g'[`=`d1'-tm(2000m1)+1']
        local b = ma12_`m'_`g'[`=`d2'-tm(2000m1)+1']
        local c = ma12_`m'_`g'[`=`d3'-tm(2000m1)+1']
        post `pf' ("`g'") ("`nm'") (`a') (`b') (`c') (`c'-`a') (`c'-`b')
    }
}
postclose `pf'
preserve
use "$TAB/02b_rates_by_age.dta", clear
format v_* d_* %6.2f
list, sep(0) noobs abbreviate(20)
export delimited using "$TAB/02b_rates_by_age.csv", replace
erase "$TAB/02b_rates_by_age.dta"
restore

* ---------------------------------------------------------------
* (c) Shift-share of the 16+ LFPR change, 7 NSA age groups
*     dLFPR = sum(ds * pbar)  [composition / aging]
*           + sum(sbar * dp)  [within-group behavior]
* ---------------------------------------------------------------
capture program drop shiftshare
program define shiftshare, rclass
    * args: t0 t1 prefix ("" for same-month NSA, "ma12_" for 12-month averages)
    args t0 t1 pre
    local comp 0
    local within 0
    local tot0 0
    local tot1 0
    foreach g of global G7 {
        quietly summarize `pre's_`g' if date == `t0', meanonly
        local s0 = r(mean)
        quietly summarize `pre's_`g' if date == `t1', meanonly
        local s1 = r(mean)
        quietly summarize `pre'np_`g' if date == `t0', meanonly
        local p0 = r(mean)
        quietly summarize `pre'np_`g' if date == `t1', meanonly
        local p1 = r(mean)
        local comp   = `comp'   + (`s1' - `s0') * (`p0' + `p1') / 2
        local within = `within' + (`s0' + `s1') / 2 * (`p1' - `p0')
        local tot0 = `tot0' + `s0' * `p0'
        local tot1 = `tot1' + `s1' * `p1'
    }
    return scalar comp = `comp'
    return scalar within = `within'
    return scalar total = `tot1' - `tot0'
    return scalar lfpr0 = `tot0'
    return scalar lfpr1 = `tot1'
end

global G7 1619 2024 2534 3544 4554 5564 65p
tempname ss
postfile `ss' str40 window str12 basis lfpr_start lfpr_end d_total d_composition d_within share_composition ///
    using "$TAB/02c_shift_share_lfpr.dta", replace
local wins "2019m11 2023m11 2024m11 2025m11 2025m1"
foreach w of local wins {
    local t0 = tm(`w')
    foreach pre in "" "ma12_" {
        if "`pre'" == "" & "`w'" == "2025m1" continue
        shiftshare `t0' `last' "`pre'"
        local basis = cond("`pre'"=="", "same month", "12-mo avg")
        post `ss' ("`w' -> `lastlab'") ("`basis'") (r(lfpr0)) (r(lfpr1)) (r(total)) (r(comp)) (r(within)) (r(comp)/r(total))
    }
}
postclose `ss'
preserve
use "$TAB/02c_shift_share_lfpr.dta", clear
format lfpr_* d_* share_* %7.3f
list, sep(0) noobs abbreviate(20)
export delimited using "$TAB/02c_shift_share_lfpr.csv", replace
foreach i of numlist 1/`=_N' {
    if window[`i'] == "2025m11 -> `lastlab'" | window[`i'] == "2023m11 -> `lastlab'" {
        hl "02c LFPR shift-share `=window[`i']' (`=basis[`i']')" "d_total pp" d_total[`i']
        hl "02c LFPR shift-share `=window[`i']' (`=basis[`i']')" "d_composition pp" d_composition[`i']
        hl "02c LFPR shift-share `=window[`i']' (`=basis[`i']')" "d_within pp" d_within[`i']
    }
}
erase "$TAB/02c_shift_share_lfpr.dta"
restore

* ---------------------------------------------------------------
* (d) January population-control jumps vs ordinary within-year aging
*     Composition shift each Dec->Jan vs Jan->last month of the year.
*     Shares barely move seasonally, so a big Dec->Jan composition
*     move is mostly BLS re-weighting to new Census population estimates.
* ---------------------------------------------------------------
tempname pj
postfile `pj' year comp_dec_to_jan comp_jan_to_end n_months_rest comp_per_month_rest jump_minus_one_month d_sa_lfpr_dec_to_jan ///
    using "$TAB/02d_january_population_controls.dta", replace
summarize year, meanonly
local ylast = r(max)
forvalues y = 2001/`ylast' {
    local tdec = tm(`=`y'-1'm12)
    local tjan = tm(`y'm1)
    local tend = min(tm(`y'm12), `last')
    shiftshare `tdec' `tjan' ""
    local cj = r(comp)
    shiftshare `tjan' `tend' ""
    local cr = r(comp)
    local nm = `tend' - `tjan'
    quietly summarize lfpr if date == `tjan', meanonly
    local l1 = r(mean)
    quietly summarize lfpr if date == `tdec', meanonly
    local l0 = r(mean)
    post `pj' (`y') (`cj') (`cr') (`nm') (`cr'/`nm') (`cj' - `cr'/`nm') (`l1' - `l0')
}
postclose `pj'
preserve
use "$TAB/02d_january_population_controls.dta", clear
format comp_* jump_* d_sa* %7.3f
list, sep(0) noobs
export delimited using "$TAB/02d_january_population_controls.csv", replace
summarize comp_dec_to_jan if year == 2025, meanonly
hl "02d January composition shift" "Dec24->Jan25 (pp of LFPR)" r(mean)
summarize comp_dec_to_jan if year == 2026, meanonly
hl "02d January composition shift" "Dec25->Jan26 (pp of LFPR)" r(mean)
summarize comp_per_month_rest if inrange(year, 2015, 2026), meanonly
hl "02d ordinary monthly composition shift" "avg per month 2015-2026 (pp)" r(mean)
twoway (bar comp_dec_to_jan year, color(gs10)) (connected comp_jan_to_end year, lcolor(black) mcolor(black) msize(small)), ///
    title("Composition (aging) effect on 16+ LFPR") ///
    subtitle("Dec-to-Jan step (population controls) vs rest of the year") ///
    ytitle("Percentage points") xtitle("") legend(order(1 "Dec->Jan" 2 "Jan->Dec (11 months)") rows(1)) ///
    note("Shift-share composition term, 7 NSA age groups. Source: BLS CPS.")
graph export "$FIG/02d_january_population_controls.png", replace width(1800)
erase "$TAB/02d_january_population_controls.dta"
restore

* ---------------------------------------------------------------
* (e) The "-708k prime-age jobs" claim: employment level vs population
* ---------------------------------------------------------------
foreach v in emp_2554 pop_2554_impl emp_4554 {
    quietly summarize `v' if date == `last', meanonly
    local a = r(mean)
    quietly summarize `v' if date == `last' - 12, meanonly
    local dd = `a' - r(mean)
    hl "02e year-over-year change to `lastlab' (thous)" "`v'" `dd'
}
quietly summarize pop_2554_impl if date == tm(2026m1), meanonly
local j1 = r(mean)
quietly summarize pop_2554_impl if date == tm(2025m12), meanonly
local dd = `j1' - r(mean)
hl "02e implied prime-age population" "Dec25->Jan26 step (thous)" `dd'
quietly summarize emp_2554 if date == tm(2026m1), meanonly
local j1 = r(mean)
quietly summarize emp_2554 if date == tm(2025m12), meanonly
local dd = `j1' - r(mean)
hl "02e prime-age employment level" "Dec25->Jan26 step (thous)" `dd'

twoway (tsline emp_2554 if date >= tm(2022m1), yaxis(1) lcolor(black)) ///
       (tsline pop_2554_impl if date >= tm(2022m1), yaxis(2) lcolor(gs9) lpattern(dash)), ///
    xline(`=tm(2025m1)' `=tm(2026m1)', lcolor(gs12)) ///
    title("Prime-age employment level vs implied population") ///
    subtitle("Gray lines = January population-control updates") ///
    ytitle("Employed, thous", axis(1)) ytitle("Population, thous", axis(2)) xtitle("") ///
    legend(order(1 "Employed 25-54" 2 "Implied population 25-54") rows(1))
graph export "$FIG/02e_prime_age_levels.png", replace width(1800)
