*===============================================================================================
* File:      12_ui_exhaustion.do
* Purpose:   H3: do people leave the labor force when their unemployment benefits run out?
* Inputs:    IPUMS-CPS extract; data/raw/dol/ar5159.csv, data/raw/dol/state_max_weeks.csv; data/clean/bls_monthly.dta
* Outputs:   data/clean/ipums_ui_*.dta; output/tables/12a-12e, 12_headline.csv; figures 12_*
* Supports:  Finding F19; post benefit-exhaustion numbers (39% vs 36%, about 0.03 pt of U-3)
*            Post: Substack, Dec 9, 2026 ("Spent a Tuesday Night Trying to Prove Justin Wolfers Wrong")
* Author:    Travis A. Tatman
* Date:      Dec 9, 2026
*===============================================================================================
*
* Run by 00_master.do, or on its own:  do code/12_ui_exhaustion.do
*
* Logic
*   Benefit exhaustion leaves a fingerprint: a jump in the chance an unemployed person moves
*   to "not in labor force" (U->N) right after their state's maximum benefit weeks, among
*   job losers (mostly UI-eligible) but not among re-entrants / new entrants (mostly not
*   eligible; the placebo). Short-benefit states (12-20 weeks) give a cleaner test than
*   26-week states because 26 and 52 are heaping points in reported unemployment duration.
*
* Data
*   IPUMS-CPS basic monthly extract (data/raw/ipums/cps_000NN.dta), linked month t -> t+1 by
*     CPSIDP, same rules as 10_ipums_flows.do (same sex, age change 0-1), LNKFW1MWT on the
*     month-t record (verified in 10), WTFINL fallback.
*   DOL ETA 5159 (data/raw/dol/ar5159.csv, oui.doleta.gov/unemploy/csv/ar5159.csv):
*     c51 = first payments, state UI (total); c56 = final payments, state UI = benefit
*     exhaustions. Column map from DOL ET Handbook 402, table ar5159
*     (oui.doleta.gov/dmstree/handbooks/402/402_4/4024c6/4024c6.pdf).
*   State maximum weeks: data/raw/dol/state_max_weeks.csv. 2026 column = CBPP table
*     "How Many Weeks of Unemployment Compensation Are Available?" (updated Nov 17, 2026).
*     2018 column = approximate, NOT verified against a dated source (see status column).
*
* Codes used
*   EMPSTAT 10/12 E; 20/21/22 U; 30-36 N.
*   WHYUNEMP (IPUMS): 1 job loser on layoff, 2 other job loser, 3 temporary job ended,
*     4 job leaver, 5 re-entrant, 6 new entrant (printed and checked below).
*     Job losers = 1,2,3. Placebo = 5,6. Leavers (4) kept out of the DiD.
*   DURUNEMP weeks unemployed (999 = NIU). Heaps at 4, 8, 12, 26, 52.
*
* Windows: 2017-19 (36 months) vs latest 12 months (2025m11-2026m10; 2025m10 missing).
* Caveats: reported duration has recall error and heaping; individual benefit entitlement
*   is often shorter than the state maximum (sliding scales), which smears the spike; UI
*   recipiency is well under half of the unemployed, so the U-3 effect is capped.

version 17
set more off

* ---------------------------------------------------------------- setup (standalone-safe)
if "$PROJ" == "" {
    capture confirm file "code/series.csv"
    if _rc capture cd ".."
    global PROJ "`c(pwd)'"
}
capture adopath + "$PROJ/code"
if "$TAB"   == "" global TAB   "$PROJ/output/tables"
if "$FIG"   == "" global FIG   "$PROJ/output/figures"
if "$CLEAN" == "" global CLEAN "$PROJ/data/clean"
global CURRENT_DO "12_ui_exhaustion.do"
set scheme s1color

* headline file for this do-file only (not headline_results.csv)
capture program drop hl12
program define hl12
    args section item value
    tempname fh
    file open `fh' using "$TAB/12_headline.csv", write text append
    file write `fh' `"`section',`item',"' %12.6f (`value') _n
    file close `fh'
end
tempname fh0
file open `fh0' using "$TAB/12_headline.csv", write text replace
file write `fh0' "section,item,value" _n
file close `fh0'

* ---------------------------------------------------------------- find the extract
local raw ""
local dtas : dir "$PROJ/data/raw/ipums" files "cps_*.dta"
local dtas : list sort dtas
foreach f of local dtas {
    local raw "$PROJ/data/raw/ipums/`f'"
}
if "`raw'" == "" {
    di as error "No IPUMS extract (.dta) in data/raw/ipums. Unzip it first."
    exit 601
}
di as txt "Extract: `raw'"

* ---------------------------------------------------------------- 0. build the UI files
capture confirm file "$CLEAN/ipums_ui_pairs.dta"
local rebuild = _rc != 0 | "$IPUMS_FORCE" == "1"
if `rebuild' {
    use year month cpsidp age sex empstat wtfinl lnkfw1mwt durunemp whyunemp statefip asecflag ///
        using "`raw'", clear
    label list WHYUNEMP
    drop if asecflag == 1
    drop asecflag
    keep if age >= 16
    gen int ym = ym(year, month)
    format ym %tm
    gen byte st = cond(inlist(empstat, 10, 12), 1, cond(inlist(empstat, 20, 21, 22), 2, ///
        cond(inrange(empstat, 30, 36), 3, .)))
    drop if missing(st)
    drop empstat

    * monthly cross-section totals: labor force, unemployed, long-duration, losers
    preserve
        gen double lf   = wtfinl * (st <= 2)
        gen double un   = wtfinl * (st == 2)
        gen double u27  = wtfinl * (st == 2 & inrange(durunemp, 27, 998))
        gen double ulos = wtfinl * (st == 2 & inlist(whyunemp, 1, 2, 3))
        collapse (sum) lf un u27 ulos, by(ym)
        save "$CLEAN/ipums_ui_monthly.dta", replace
    restore

    * cross-section of the unemployed (for counts of people past exhaustion)
    preserve
        keep if st == 2
        keep ym statefip durunemp whyunemp wtfinl
        compress
        save "$CLEAN/ipums_ui_unemp_xs.dta", replace
    restore

    * linked t -> t+1 pairs for people unemployed at t
    drop if missing(cpsidp) | cpsidp == 0
    duplicates drop cpsidp ym, force
    sort cpsidp ym
    by cpsidp: gen byte lk = _n < _N & ym[_n + 1] == ym + 1
    by cpsidp: replace lk = 0 if lk & sex[_n + 1] != sex
    by cpsidp: replace lk = 0 if lk & !(inrange(age[_n + 1] - age, 0, 1) | (age >= 80 & age[_n + 1] >= 80))
    by cpsidp: gen byte st1 = st[_n + 1] if lk
    keep if st == 2 & lk
    gen double w = lnkfw1mwt
    replace w = wtfinl if missing(w) | w <= 0
    keep ym statefip durunemp whyunemp st1 w age
    compress
    save "$CLEAN/ipums_ui_pairs.dta", replace
}

* state maximum weeks
import delimited using "$PROJ/data/raw/dol/state_max_weeks.csv", varnames(1) clear
keep statefip maxwk_2026 maxwk_2018
tempfile maxwk
save `maxwk'

* common recodes, as a program so each section can reload cleanly
capture program drop ui_prep
program define ui_prep
    gen byte period = 1 if inrange(ym, tm(2017m1), tm(2019m12))
    replace period = 2 if inrange(ym, tm(2025m11), tm(2026m10))
    label define period 1 "2017-19" 2 "Latest 12m", replace
    label values period period
    keep if !missing(period)
    keep if durunemp < 999 & !missing(durunemp)
    gen byte grp = cond(inlist(whyunemp, 1, 2, 3), 1, cond(inlist(whyunemp, 5, 6), 2, ///
        cond(whyunemp == 4, 3, .)))
    label define grp 1 "Job losers" 2 "Re-entrants/new entrants" 3 "Job leavers", replace
    label values grp grp
    gen byte loser = grp == 1
    gen int dbin = cond(durunemp <= 52, 2 * floor(durunemp / 2), 54)
    gen byte maxwk = cond(period == 1, maxwk_2018, maxwk_2026)
    gen int evt = durunemp - maxwk
    gen byte short = maxwk < 26
end

* ================================================================ A. hazard by duration
use "$CLEAN/ipums_ui_pairs.dta", clear
merge m:1 statefip using `maxwk', keep(match master) nogen
ui_prep
gen byte un1 = st1 == 3
gen byte ue1 = st1 == 1
gen byte one = 1
preserve
    keep if inlist(grp, 1, 2)
    collapse (mean) un1 ue1 (rawsum) nobs = one [aw = w], by(period grp dbin)
    replace un1 = 100 * un1
    replace ue1 = 100 * ue1
    export delimited using "$TAB/12a_hazard_by_duration.csv", replace
    local opts xline(12 16 20 26, lpattern(dash) lcolor(gs10)) xlabel(0(4)52 54 "53+") ///
        ylabel(, angle(horizontal)) xtitle("Weeks unemployed at month t") legend(rows(1) size(small))
    twoway (connected un1 dbin if grp == 1 & period == 1, lcolor(gs8) mcolor(gs8) msize(small)) ///
           (connected un1 dbin if grp == 1 & period == 2, lcolor(navy) mcolor(navy) msize(small)), ///
        `opts' ytitle("% leaving the labor force next month") ///
        title("Job losers (mostly eligible for benefits)", size(medium)) ///
        legend(order(1 "2017-19" 2 "Latest 12 months")) name(gA1, replace) nodraw
    twoway (connected un1 dbin if grp == 2 & period == 1, lcolor(gs8) mcolor(gs8) msize(small)) ///
           (connected un1 dbin if grp == 2 & period == 2, lcolor(cranberry) mcolor(cranberry) msize(small)), ///
        `opts' ytitle("% leaving the labor force next month") ///
        title("Re-entrants and new entrants (placebo)", size(medium)) ///
        legend(order(1 "2017-19" 2 "Latest 12 months")) name(gA2, replace) nodraw
    graph combine gA1 gA2, rows(1) ycommon xsize(11) ysize(5) ///
        title("Do people stop looking when benefits run out?") ///
        subtitle("Chance an unemployed person leaves the labor force next month, by weeks unemployed") ///
        note("Source: IPUMS-CPS basic monthly, matched month to month, weighted (LNKFW1MWT). Dashed lines at 12, 16, 20 and 26 weeks" ///
             "(common state benefit limits). 26 and 52 weeks are heaping points in reported duration.", size(vsmall)) ///
        name(main, replace)
    savefig 12a_hazard_by_duration, caption("U to N hazard by weeks unemployed, job losers vs placebo, 2017-19 vs latest 12m") tags(ui) star
restore

* ================================================================ B. event time and DiD
* event-time plot: job losers, short-benefit vs 26+ week states
preserve
    keep if grp == 1 & inrange(evt, -20, 21)
    gen int ebin = 2 * floor(evt / 2)
    collapse (mean) un1 ue1 (rawsum) nobs = one [aw = w], by(period short ebin)
    replace un1 = 100 * un1
    replace ue1 = 100 * ue1
    export delimited using "$TAB/12b_event_time.csv", replace
    local eopts xline(-0.5, lcolor(gs6)) xlabel(-20(4)20) ylabel(, angle(horizontal)) ///
        xtitle("Weeks relative to state's maximum benefit weeks (0 = benefits just ran out)") legend(rows(1) size(small))
    twoway (connected un1 ebin if period == 2 & short == 1, lcolor(cranberry) mcolor(cranberry) msize(small)) ///
           (connected un1 ebin if period == 2 & short == 0, lcolor(navy) mcolor(navy) msize(small)), ///
        `eopts' ytitle("% leaving the labor force next month") ///
        title("Latest 12 months", size(medium)) ///
        legend(order(1 "Short-benefit states (12-24 wks)" 2 "26+ week states")) name(gB2, replace) nodraw
    twoway (connected un1 ebin if period == 1 & short == 1, lcolor(cranberry) mcolor(cranberry) msize(small)) ///
           (connected un1 ebin if period == 1 & short == 0, lcolor(navy) mcolor(navy) msize(small)), ///
        `eopts' ytitle("% leaving the labor force next month") ///
        title("2017-19 (state limits approximate)", size(medium)) ///
        legend(order(1 "Short-benefit states" 2 "26+ week states")) name(gB1, replace) nodraw
    graph combine gB1 gB2, rows(1) ycommon xsize(11) ysize(5) ///
        title("Job losers: exits around the week benefits run out") ///
        note("Source: IPUMS-CPS matched pairs, job losers only. Event time = weeks unemployed minus the state's maximum regular UI weeks." ///
             "2026 limits: CBPP (Nov 17, 2026). 2017-19 limits approximate. Individual entitlements are often shorter than the state maximum.", size(vsmall)) ///
        name(main, replace)
    savefig 12b_event_time, caption("U to N hazard around benefit exhaustion, short vs 26-week states") tags(ui) star
restore

* DiD regressions: post-exhaustion window (0-4 weeks after the state max) x job loser
keep if inlist(grp, 1, 2) & inrange(durunemp, 1, 52)
gen byte post = inrange(evt, 0, 4)
tempname ph
postfile `ph' str12 period str26 sample str6 outcome double(b se lo hi) long n using "$TAB/12b_did.dta", replace
foreach p in 1 2 {
    local plab = cond(`p' == 1, "2017-19", "Latest 12m")
    foreach s in all short {
        foreach y in un1 ue1 {
            local cond "period == `p'"
            if "`s'" == "short" local cond "`cond' & short == 1"
            quietly reg `y' i.post##i.loser i.dbin i.statefip i.ym [pw = w] if `cond', vce(cluster statefip)
            local b  = 100 * _b[1.post#1.loser]
            local se = 100 * _se[1.post#1.loser]
            local t  = invttail(e(df_r), 0.025)
            post `ph' ("`plab'") ("`s'") ("`y'") (`b') (`se') (`b' - `t' * `se') (`b' + `t' * `se') (e(N))
            di as txt "`plab' `s' `y': excess = " %6.2f `b' " pp (se " %5.2f `se' ")"
        }
    }
}
* change between periods (pooled, all states, U->N)
quietly reg un1 i.post##i.loser##i.period i.dbin##i.period i.statefip i.ym [pw = w], vce(cluster statefip)
local bchg  = 100 * _b[1.post#1.loser#2.period]
local sechg = 100 * _se[1.post#1.loser#2.period]
local t = invttail(e(df_r), 0.025)
post `ph' ("change") ("all") ("un1") (`bchg') (`sechg') (`bchg' - `t' * `sechg') (`bchg' + `t' * `sechg') (e(N))
postclose `ph'

* long-duration losers' monthly exit rate (for the stock effect in C)
foreach p in 1 2 {
    quietly summarize ue1 [aw = w] if period == `p' & loser & inrange(evt, 0, 8)
    local fue`p' = r(mean)
    quietly summarize un1 [aw = w] if period == `p' & loser & inrange(evt, 0, 8)
    local fun`p' = r(mean)
}

use "$TAB/12b_did.dta", clear
export delimited using "$TAB/12b_did.csv", replace
list, noobs sep(0) abbrev(12)
foreach p in "2017-19" "Latest 12m" {
    local k = cond("`p'" == "2017-19", 1, 2)
    foreach s in all short {
        quietly summarize b if period == "`p'" & sample == "`s'" & outcome == "un1"
        local b`k'`s' = r(mean)
        quietly summarize lo if period == "`p'" & sample == "`s'" & outcome == "un1"
        local lo`k'`s' = r(mean)
        quietly summarize hi if period == "`p'" & sample == "`s'" & outcome == "un1"
        local hi`k'`s' = r(mean)
        hl12 "12b_did" "excess_UN_pp_`s'_p`k'" `b`k'`s''
        hl12 "12b_did" "excess_UN_lo_`s'_p`k'" `lo`k'`s''
        hl12 "12b_did" "excess_UN_hi_`s'_p`k'" `hi`k'`s''
    }
}
hl12 "12b_did" "change_excess_UN_pp" `bchg'

* ================================================================ C. effect on U-3
* job losers past exhaustion (0-4 weeks after the state max), monthly average, cross-section
use "$CLEAN/ipums_ui_unemp_xs.dta", clear
merge m:1 statefip using `maxwk', keep(match master) nogen
ui_prep
gen double npost = wtfinl * (loser & inrange(evt, 0, 4))
gen double npast = wtfinl * (loser & evt >= 0)
collapse (sum) npost npast, by(period ym)
merge 1:1 ym using "$CLEAN/ipums_ui_monthly.dta", keep(match) nogen
collapse (mean) npost npast lf un u27 ulos, by(period)
tempname pc
postfile `pc' str12 period str10 bound double(excess_hazard_pp npost_k monthly_excess_k annual_excess_k flow_pp_lf stock_k stock_pp_ur) using "$TAB/12c_effect.dta", replace
forvalues k = 1/2 {
    local plab = cond(`k' == 1, "2017-19", "Latest 12m")
    quietly summarize npost if period == `k'
    local np = r(mean)
    quietly summarize lf if period == `k'
    local lf = r(mean)
    local dur = 1 / (`fue`k'' + `fun`k'')
    foreach bd in point lo hi {
        if "`bd'" == "point" local h = `b`k'all'
        if "`bd'" == "lo"    local h = `lo`k'all'
        if "`bd'" == "hi"    local h = `hi`k'all'
        local mx = (`h' / 100) * `np'
        local stock = `mx' * `dur'
        post `pc' ("`plab'") ("`bd'") (`h') (`np' / 1000) (`mx' / 1000) (12 * `mx' / 1000) ///
            (100 * 12 * `mx' / `lf') (`stock' / 1000) (100 * `stock' / `lf')
    }
    local npk = `np' / 1000
    hl12 "12c" "npost_thous_p`k'" `npk'
    hl12 "12c" "remaining_spell_months_p`k'" `dur'
}
postclose `pc'
use "$TAB/12c_effect.dta", clear
export delimited using "$TAB/12c_effect.csv", replace
list, noobs sep(0) abbrev(14)
foreach r in 1 2 3 4 5 6 {
    local pl = cond(period[`r'] == "2017-19", 1, 2)
    hl12 "12c" "stock_pp_ur_`=bound[`r']'_p`pl'" stock_pp_ur[`r']
    hl12 "12c" "annual_excess_thous_`=bound[`r']'_p`pl'" annual_excess_k[`r']
}

* ================================================================ D. DOL exhaustions
capture confirm file "$PROJ/data/raw/dol/ar5159.csv"
if _rc {
    di as txt "D skipped: no data/raw/dol/ar5159.csv"
}
else {
    import delimited using "$PROJ/data/raw/dol/ar5159.csv", varnames(1) clear stringcols(1 2)
    keep st rptdate c51 c56
    drop if inlist(st, "PR", "VI")
    destring c51 c56, replace force
    gen ym = mofd(date(rptdate, "YMD"))
    format ym %tm
    collapse (sum) first = c51 final = c56, by(ym)
    tsset ym
    keep if ym >= tm(2015m1)
    gen double final12 = final + L1.final + L2.final + L3.final + L4.final + L5.final + ///
        L6.final + L7.final + L8.final + L9.final + L10.final + L11.final
    gen double first12 = first + L1.first + L2.first + L3.first + L4.first + L5.first + ///
        L6.first + L7.first + L8.first + L9.first + L10.first + L11.first
    gen double exh_rate = 100 * final12 / L6.first12
    gen double final_k = final / 1000
    gen double final_ma = (final + L1.final + L2.final) / 3000
    label variable exh_rate "Exhaustion rate (%): 12-mo final payments / 12-mo first payments lagged 6 mo"
    export delimited ym first final exh_rate using "$TAB/12d_dol_exhaustions.csv", replace
    quietly summarize ym
    local last = r(max)
    foreach v in final_k exh_rate first {
        quietly summarize `v' if inrange(ym, tm(2017m1), tm(2019m12))
        local a = r(mean)
        quietly summarize `v' if inrange(ym, `last' - 11, `last')
        local c = r(mean)
        hl12 "12d_dol" "`v'_2017_19" `a'
        hl12 "12d_dol" "`v'_latest12" `c'
        di as txt "`v': 2017-19 " %9.1f `a' "   latest 12m " %9.1f `c'
    }
    quietly summarize exh_rate if ym == `last'
    hl12 "12d_dol" "exh_rate_latest_month" r(mean)
    di as txt "Latest DOL month: " %tm `last'
    twoway (line final_ma ym if ym >= tm(2017m1), lcolor(navy) yaxis(1)) ///
           (line exh_rate ym if ym >= tm(2017m1), lcolor(cranberry) lpattern(dash) yaxis(2)), ///
        xline(`=tm(2020m3)', lcolor(gs12)) ylabel(, angle(horizontal) axis(1)) ylabel(, angle(horizontal) axis(2)) ///
        ytitle("Benefit exhaustions per month (thousands, 3-mo avg)", axis(1)) ///
        ytitle("Exhaustion rate (%)", axis(2)) xtitle("") ///
        title("How many people run out of unemployment benefits?") ///
        subtitle("Regular state UI final payments, all states and DC") ///
        legend(order(1 "Exhaustions (left)" 2 "Exhaustion rate (right)") rows(1)) ///
        note("Source: DOL ETA 5159 (ar5159.csv): c56 final payments, c51 first payments, state UI. Exhaustion rate = 12-month final payments /" ///
             "12-month first payments lagged 6 months. 2020-21 reflects pandemic programs.", size(vsmall)) ///
        name(main, replace)
    savefig 12d_dol_exhaustions, caption("UI benefit exhaustions and exhaustion rate, DOL ETA 5159") tags(ui) star
}

* ================================================================ E. long-duration share
use "$CLEAN/ipums_ui_monthly.dta", clear
gen byte period = 1 if inrange(ym, tm(2017m1), tm(2019m12))
replace period = 2 if inrange(ym, tm(2025m11), tm(2026m10))
gen double sh27 = 100 * u27 / un
gen double shlos = 100 * ulos / un
collapse (mean) sh27 shlos if !missing(period), by(period)
gen str8 source = "IPUMS"
tempfile e1
save `e1'
use "$CLEAN/bls_monthly.dta", clear
gen byte period = 1 if inrange(date, tm(2017m1), tm(2019m12))
replace period = 2 if inrange(date, tm(2025m11), tm(2026m11))
gen double sh27 = 100 * u_27p / unemp
gen double shlos = 100 * u_loser / unemp
collapse (mean) sh27 shlos if !missing(period), by(period)
gen str8 source = "BLS_SA"
append using `e1'
order source period
export delimited using "$TAB/12e_duration_share.csv", replace
list, noobs sep(0)
forvalues r = 1/`=_N' {
    hl12 "12e" "share27plus_`=source[`r']'_p`=period[`r']'" sh27[`r']
    hl12 "12e" "share_losers_`=source[`r']'_p`=period[`r']'" shlos[`r']
}

di as txt _n "12_ui_exhaustion.do finished."
