*===============================================================================================
* File:      06_treadmill.do
* Purpose:   Split the labor-force change into population growth, aging mix and within-age behavior; U-3 counterfactuals.
* Inputs:    data/clean/bls_monthly.dta
* Outputs:   output/tables/06a, 06b, 06b2, 06c; figures 06_*
* Supports:  Findings F11-F12; inputs to 08_causes.do
*            Post: Substack, Dec 9, 2026 ("Spent a Tuesday Night Trying to Prove Justin Wolfers Wrong")
* Author:    Travis A. Tatman
* Date:      Dec 8, 2026
*===============================================================================================
* and is that why U-3 fell?
*  A. Baseline table, Nov 2025 vs Nov 2026 (NSA), 7 age groups + total + foreign/native-born
*  B. Labor-force change = population growth + aging mix + within-age behavior (midpoint, exact)
*     for Nov25->Nov26, the Dec25->Jan26 population-control step, and Nov25->Nov26 excluding that step
*  C. U-3 counterfactuals holding employment at actual (upper bound: retirees jobs get refilled)
*     vs the composition lower bound (retirees jobs leave with them)
*  D. Figures: 06_lf_waterfall, 06_ur_bounds, 06_rolling_yoy
* All levels in thousands. NSA data, so only same-month or full-segment comparisons are clean.

use "$CLEAN/bls_monthly.dta", clear
local G 1619 2024 2534 3544 4554 5564 65p
local t0 = tm(2025m11)
local t1 = tm(2026m11)
local tdec = tm(2025m12)
local tjan = tm(2026m1)

* Totals built from the 7 groups so everything adds up
capture drop P LFs Es Lr
egen P   = rowtotal(n_pop_1619 n_pop_2024 n_pop_2534 n_pop_3544 n_pop_4554 n_pop_5564 n_pop_65p), missing
egen LFs = rowtotal(n_lf_1619 n_lf_2024 n_lf_2534 n_lf_3544 n_lf_4554 n_lf_5564 n_lf_65p), missing
egen Es  = rowtotal(n_emp_1619 n_emp_2024 n_emp_2534 n_emp_3544 n_emp_4554 n_emp_5564 n_emp_65p), missing
gen Lr = LFs / P
foreach g of local G {
    capture drop sh_`g' pr_`g'
    gen sh_`g' = n_pop_`g' / P
    gen pr_`g' = n_lf_`g' / n_pop_`g'
}
capture confirm variable n_pop_fb
local hasfb = !_rc

* ---------------------------------------------------------------
* Decomposition over a lag of k months, stored in variables with suffix
*   popg  = dP x avg(LF/P)
*   aging = avg(P) x sum dShare_g x avg(LFPR_g)
*   withn = avg(P) x sum avg(Share_g) x dLFPR_g
*   popg + aging + withn = dLF exactly
* ---------------------------------------------------------------
capture program drop lfdec
program define lfdec
    args k sfx G
    quietly {
        gen Pm_`sfx' = (P + L`k'.P) / 2
        gen popg_`sfx' = (P - L`k'.P) * (Lr + L`k'.Lr) / 2
        gen aging_`sfx' = 0
        gen withn_`sfx' = 0
        foreach g of local G {
            replace aging_`sfx' = aging_`sfx' + Pm_`sfx' * (sh_`g' - L`k'.sh_`g') * (pr_`g' + L`k'.pr_`g') / 2
            replace withn_`sfx' = withn_`sfx' + Pm_`sfx' * (sh_`g' + L`k'.sh_`g') / 2 * (pr_`g' - L`k'.pr_`g')
        }
        replace aging_`sfx' = . if missing(popg_`sfx')
        replace withn_`sfx' = . if missing(popg_`sfx')
        gen dlf_`sfx'  = LFs - L`k'.LFs
        gen demp_`sfx' = Es - L`k'.Es
        gen dpop_`sfx' = P - L`k'.P
        capture confirm variable n_pop_fb
        if !_rc {
            gen popfb_`sfx' = (n_pop_fb - L`k'.n_pop_fb) * (Lr + L`k'.Lr) / 2
            gen popnb_`sfx' = (n_pop_nb - L`k'.n_pop_nb) * (Lr + L`k'.Lr) / 2
            gen dlffb_`sfx' = n_lf_fb - L`k'.n_lf_fb
            gen dlfnb_`sfx' = n_lf_nb - L`k'.n_lf_nb
        }
    }
end
lfdec 12 y  "`G'"
lfdec 1  m1 "`G'"
lfdec 10 m10 "`G'"

* pull a value at a date into a local
capture program drop at
program define at, rclass
    args v t
    quietly summarize `v' if date == `t', meanonly
    return scalar v = r(mean)
end

* ---------------------------------------------------------------
* A. Baseline table
* ---------------------------------------------------------------
tempname pf
tempfile base
postfile `pf' str12 group pop0 pop1 dpop lf0 lf1 dlf emp0 emp1 demp un0 un1 dun ///
    lfpr0 lfpr1 dlfpr ur0 ur1 dur popsh0 popsh1 dpopsh using `base'
local rows `G' total
if `hasfb' local rows `rows' fb nb
foreach g of local rows {
    if "`g'" == "total" {
        local pv P
        local lv LFs
        local ev Es
    }
    else {
        local pv n_pop_`g'
        local lv n_lf_`g'
        local ev n_emp_`g'
    }
    foreach t in 0 1 {
        at `pv' `t`t''
        local p`t' = r(v)
        at `lv' `t`t''
        local l`t' = r(v)
        at `ev' `t`t''
        local e`t' = r(v)
        at P `t`t''
        local P`t' = r(v)
        local u`t' = `l`t'' - `e`t''
        local lfpr`t' = 100 * `l`t'' / `p`t''
        local ur`t' = 100 * `u`t'' / `l`t''
        local sh`t' = 100 * `p`t'' / `P`t''
    }
    post `pf' ("`g'") (`p0') (`p1') (`p1'-`p0') (`l0') (`l1') (`l1'-`l0') (`e0') (`e1') (`e1'-`e0') ///
        (`u0') (`u1') (`u1'-`u0') (`lfpr0') (`lfpr1') (`lfpr1'-`lfpr0') (`ur0') (`ur1') (`ur1'-`ur0') ///
        (`sh0') (`sh1') (`sh1'-`sh0')
}
postclose `pf'
preserve
use `base', clear
label var group "Age group (fb/nb = foreign/native-born, 16+)"
export delimited using "$TAB/06a_baseline.csv", replace
di as txt _n "A. Baseline, Nov 2025 (0) vs Nov 2026 (1), NSA, thousands and %"
format pop* lf0 lf1 dlf emp* un* %9.0fc
format lfpr* ur* popsh* dpopsh %6.2f
list group pop0 pop1 dpop lf0 lf1 dlf emp0 emp1 demp, noobs sep(7) abbrev(8)
list group un0 un1 dun lfpr0 lfpr1 dlfpr ur0 ur1 dur popsh0 popsh1 dpopsh, noobs sep(7) abbrev(8)
restore

* ---------------------------------------------------------------
* B. Labor-force decomposition, three windows
* ---------------------------------------------------------------
* window values: y at t1 (Nov25->Nov26), m1 at Jan26 (step), excl = m1 at Dec25 + m10 at Nov26
local comps popg aging withn dlf demp dpop
if `hasfb' local comps `comps' popfb popnb dlffb dlfnb
foreach c of local comps {
    at `c'_y `t1'
    local `c'_full = r(v)
    at `c'_m1 `tjan'
    local `c'_step = r(v)
    at `c'_m1 `tdec'
    local a = r(v)
    at `c'_m10 `t1'
    local `c'_excl = `a' + r(v)
}
tempname pb
tempfile dec
postfile `pb' str40 window popg aging withn dlf demp dpop popfb popnb dlffb dlfnb using `dec'
foreach w in full step excl {
    local lab = cond("`w'"=="full", "Nov 2025 -> Nov 2026", cond("`w'"=="step", "Dec 2025 -> Jan 2026 (population-control step)", "Nov 2025 -> Nov 2026 excluding the Jan step"))
    * excl window sums Nov->Dec and Jan->Nov NSA changes, so dLF, dEmp and within-age carry the seasonal
    * rebound after January; only the population and aging parts are clean there. Blank the seasonal ones.
    if "`w'" == "excl" {
        local dlf_excl = .
        local demp_excl = .
    }
    if `hasfb' post `pb' ("`lab'") (`popg_`w'') (`aging_`w'') (`withn_`w'') (`dlf_`w'') (`demp_`w'') (`dpop_`w'') (`popfb_`w'') (`popnb_`w'') (`dlffb_`w'') (`dlfnb_`w'')
    else post `pb' ("`lab'") (`popg_`w'') (`aging_`w'') (`withn_`w'') (`dlf_`w'') (`demp_`w'') (`dpop_`w'') (.) (.) (.) (.)
    foreach c in popg aging withn dlf demp {
        hl "06b_`w'" "`c'_thous" ``c'_`w''
    }
    if `hasfb' {
        hl "06b_`w'" "popfb_thous" `popfb_`w''
        hl "06b_`w'" "popnb_thous" `popnb_`w''
    }
}
postclose `pb'
preserve
use `dec', clear
export delimited using "$TAB/06b_lf_decomposition.csv", replace
di as txt _n "B. Labor-force change (thousands): population growth + aging mix + within-age behavior = dLF"
format popg-dlfnb %9.0fc
list, noobs abbrev(12)
restore
local stepshare = 100 * `aging_step' / `aging_full'
hl "06b" "aging_share_in_jan_step_pct" `stepshare'

* B2. Is the Jan 2026 aging step unusual? Dec->Jan aging effect each year vs the average non-January month
preserve
gen yr = year(dofm(date))
gen mo = month(dofm(date))
gen jan_aging = aging_m1 if mo == 1
gen oth_aging = aging_m1 if mo != 1
gen jan_dpop  = dpop_m1 if mo == 1
collapse (mean) jan_aging oth_aging jan_dpop, by(yr)
keep if yr >= 2016
label var jan_aging "Dec->Jan aging-mix effect on LF (thous)"
label var oth_aging "Avg monthly aging-mix effect, Feb-Dec (thous)"
label var jan_dpop  "Dec->Jan change in 16+ population (thous)"
export delimited using "$TAB/06b2_january_steps.csv", replace
di as txt _n "B2. January population-control steps: aging effect in the Dec->Jan step vs a normal month"
format jan_aging oth_aging jan_dpop %9.0fc
list, noobs
quietly summarize oth_aging if yr == 2026
local normal_month = r(mean)
restore
local step_excess = `aging_step' - `normal_month'
hl "06b2" "aging_jan2026_step_thous" `aging_step'
hl "06b2" "aging_normal_month_2026_thous" `normal_month'
hl "06b2" "aging_jan2026_excess_over_normal_thous" `step_excess'

* ---------------------------------------------------------------
* C. U-3 counterfactuals at Nov 2026, holding employment at actual
* ---------------------------------------------------------------
at LFs `t1'
local LF1 = r(v)
at Es `t1'
local E1 = r(v)
at LFs `t0'
local LF0 = r(v)
at Es `t0'
local E0 = r(v)
local ur0 = 100 * (1 - `E0'/`LF0')
local ur1 = 100 * (1 - `E1'/`LF1')
* lower bound: hold Nov 2025 labor-force age mix, Nov 2026 group URs (retirees jobs leave with them)
local urcomp = 0
foreach g of local G {
    at n_lf_`g' `t0'
    local a = r(v)
    at n_lf_`g' `t1'
    local b = r(v)
    at n_emp_`g' `t1'
    local c = r(v)
    local urcomp = `urcomp' + (`a'/`LF0') * 100 * (1 - `c'/`b')
}
tempname pc
tempfile cf
postfile `pc' str60 scenario window ur using `cf'
post `pc' ("Actual Nov 2026") (1) (`ur1')
post `pc' ("Actual Nov 2025") (1) (`ur0')
foreach w in full excl {
    local wn = cond("`w'"=="full", 1, 2)
    local cfa = 100*(1 - `E1'/(`LF1' - (`aging_`w'')))
    local cfw = 100*(1 - `E1'/(`LF1' - (`withn_`w'')))
    local cfp = 100*(1 - `E1'/(`LF1' - (`popg_`w'')))
    post `pc' ("No aging mix (jobs retirees leave get refilled)") (`wn') (`cfa')
    post `pc' ("No within-age exits") (`wn') (`cfw')
    post `pc' ("No population change") (`wn') (`cfp')
    hl "06c_`w'" "ur_no_aging" `cfa'
    hl "06c_`w'" "ur_no_within" `cfw'
    hl "06c_`w'" "ur_no_popgrowth" `cfp'
}
post `pc' ("No aging mix (jobs leave with retirees)") (1) (`urcomp')
postclose `pc'
hl "06c" "ur_actual_nsa_nov2026" `ur1'
hl "06c" "ur_actual_nsa_nov2025" `ur0'
hl "06c" "ur_lowerbound_composition" `urcomp'
preserve
use `cf', clear
label define win 1 "Nov25->Nov26" 2 "Nov25->Nov26 excl. Jan step"
label values window win
export delimited using "$TAB/06c_ur_counterfactuals.csv", replace
di as txt _n "C. U-3 (NSA, %) at Nov 2026 under each counterfactual, employment held at actual"
format ur %6.2f
list, noobs abbrev(20)
restore

* ---------------------------------------------------------------
* D1. Waterfall: why the labor force shrank while jobs held flat
* ---------------------------------------------------------------
preserve
clear
set obs 6
gen y = 7 - _n
gen str40 lab = ""
gen v = .
gen lo = .
gen hi = .
replace lab = "Population growth (Census-assumed)" in 1
replace v = `popg_full' in 1
replace lab = "Aging (shift toward 65+)" in 2
replace v = `aging_full' in 2
replace lab = "  of which Jan 2026 population-control step" in 3
replace v = `aging_step' in 3
replace lab = "People leaving within age groups" in 4
replace v = `withn_full' in 4
replace lab = "Net change in labor force" in 5
replace v = `dlf_full' in 5
replace lab = "Change in employment" in 6
replace v = `demp_full' in 6
* running waterfall for rows 1, 2, 4; row 3 drawn inside the aging bar
replace lo = 0 in 1
replace hi = v in 1
replace lo = hi[1] in 2
replace hi = lo + v in 2
replace lo = hi[2] - v[3] in 3
replace hi = hi[2] in 3
replace lo = hi[2] in 4
replace hi = lo + v in 4
replace lo = 0 in 5/6
replace hi = v in 5/6
gen vlab = string(round(v), "%9.0fc") + "k"
gen xlab = min(lo, hi) - 120
replace xlab = max(lo, hi) + 120 if v > 0
forvalues i = 1/6 {
    local l = lab[`i']
    local yl `yl' `=y[`i']' "`l'"
}
twoway (rbar lo hi y if inlist(_n, 1), horizontal barwidth(0.6) color("74 144 120")) ///
       (rbar lo hi y if inlist(_n, 2, 4), horizontal barwidth(0.6) color("192 80 77")) ///
       (rbar lo hi y if _n == 3, horizontal barwidth(0.35) color("192 80 77%40") lcolor("192 80 77")) ///
       (rbar lo hi y if _n == 5, horizontal barwidth(0.6) color("31 73 125")) ///
       (rbar lo hi y if _n == 6, horizontal barwidth(0.6) color(gs8)) ///
       (scatter y xlab if v < 0, msymbol(none) mlabel(vlab) mlabpos(9) mlabcolor(black)) ///
       (scatter y xlab if v >= 0, msymbol(none) mlabel(vlab) mlabpos(3) mlabcolor(black)), ///
    ylabel(`yl', angle(horizontal) noticks labsize(small)) yscale(range(0.4 6.6)) ytitle("") ///
    xline(0, lcolor(black)) xtitle("Thousands of people, Nov 2025 to Nov 2026") ///
    xscale(range(-2400 1400)) xlabel(-2000(500)1000, format(%9.0fc) labsize(small)) ///
    legend(off) title("Why the labor force shrank while jobs held flat", span) ///
    subtitle("Change in the labor force split into population, aging and behavior", span) ///
    xsize(10) ysize(6.5) graphregion(margin(l+2 r+4)) ///
    note("Source: BLS CPS, not seasonally adjusted, 7 age groups. Midpoint shift-share; the three parts sum exactly to the net change." ///
         "Light bar: part of the aging effect that arrived in the Dec 2025 to Jan 2026 population-control step (`=string(`stepshare', "%3.0f")'%)." ///
         "A normal month of aging is about `=string(-`normal_month', "%3.0f")'k; the Jan 2026 step was `=string(-`aging_step', "%5.0fc")'k." ///
         "Population growth = change in 16+ population x average participation rate." ///
         "CPS population is benchmarked to Census projections, not measured 2026 immigration; see 07_immigration.do for scenarios.", size(vsmall) span) ///
    name(main, replace)
savefig 06_lf_waterfall, caption("Labor force change Nov25-Nov26: population, aging, within-age behavior vs jobs") tags(treadmill wolfers) star
restore

* ---------------------------------------------------------------
* D2. U-3 bounds
* ---------------------------------------------------------------
preserve
use `cf', clear
drop if scenario == "Actual Nov 2025"
gen order = .
replace order = 5 if scenario == "No aging mix (jobs retirees leave get refilled)"
replace order = 4 if scenario == "No within-age exits"
replace order = 3 if scenario == "No population change"
replace order = 2 if scenario == "No aging mix (jobs leave with retirees)"
replace order = 1 if scenario == "Actual Nov 2026"
local yl 5 "No aging, jobs retirees leave get refilled (upper bound)" 4 "No people leaving within age groups" ///
         3 "No population growth" 2 "No aging, jobs leave with retirees (lower bound)" 1 "Actual, Nov 2026"
gen ulab = string(ur, "%4.2f")
local act = `ur1'
twoway (scatter order ur if window == 1 & order > 1, msymbol(O) msize(large) mcolor("31 73 125") mlabel(ulab) mlabpos(12) mlabcolor("31 73 125")) ///
       (scatter order ur if window == 2, msymbol(Oh) msize(large) mcolor("192 80 77") mlabel(ulab) mlabpos(6) mlabcolor("192 80 77")) ///
       (scatter order ur if order == 1, msymbol(D) msize(large) mcolor(black) mlabel(ulab) mlabpos(12) mlabcolor(black)), ///
    xline(`act', lcolor(gs8) lpattern(dash)) ylabel(`yl', angle(horizontal) noticks labsize(small)) ///
    yscale(range(0.5 5.6)) ytitle("") xtitle("U-3 unemployment rate, Nov 2026 (%, NSA)") ///
    legend(order(1 "Nov 2025 to Nov 2026" 2 "Excluding the Jan 2026 population-control step") rows(2) size(small) span) ///
    title("How much did aging lower unemployment?", span) ///
    subtitle("Depends on whether the jobs retirees leave get refilled", span) ///
    xsize(10) ysize(6.5) ///
    note("Source: BLS CPS, not seasonally adjusted, 7 age groups. Each counterfactual adds that labor-force change back while holding" ///
         "employment at its actual level, so everyone added back counts as unemployed (upper bound). " "Lower bound: each age group's actual Nov 2026 unemployment rate weighted by the Nov 2025 age mix." ///
         "Hollow markers drop the Jan 2026 population-control step (Nov-Dec plus Jan-Nov changes)." ///
         "The within-age term in that version still carries some seasonal noise." ///
         "Dashed line: actual U-3 (`=string(`ur1', "%4.2f")'%). NSA Nov 2025 was `=string(`ur0', "%4.2f")'%.", size(vsmall) span) ///
    name(main, replace)
savefig 06_ur_bounds, caption("U-3 Nov 2026 actual vs counterfactuals: aging upper/lower bounds, exits, population") tags(treadmill wolfers) star
restore

* ---------------------------------------------------------------
* D3. Rolling 12-month decomposition, 2015-2026
* ---------------------------------------------------------------
preserve
keep if date >= tm(2015m1)
* pandemic months swamp the scale; blank them and shade the gap
foreach c in popg aging withn demp dlf {
    replace `c'_y = . if inrange(date, tm(2020m3), tm(2021m12))
}
* stack positives up and negatives down
gen b_p0 = 0
gen b_n0 = 0
local i = 0
foreach c in popg aging withn {
    local ++i
    local j = `i' - 1
    gen pos_`c' = max(`c'_y, 0) if !missing(`c'_y)
    gen neg_`c' = min(`c'_y, 0) if !missing(`c'_y)
    gen b_p`i' = b_p`j' + pos_`c'
    gen b_n`i' = b_n`j' + neg_`c'
    gen lo_p_`c' = b_p`j'
    gen hi_p_`c' = b_p`i'
    gen lo_n_`c' = b_n`j'
    gen hi_n_`c' = b_n`i'
}
local jans
forvalues y = 2016/2026 {
    local jans `jans' `=tm(`y'm1)'
}
twoway (rbar lo_p_popg hi_p_popg date, barwidth(0.9) color("74 144 120") lwidth(none)) ///
       (rbar lo_n_popg hi_n_popg date, barwidth(0.9) color("74 144 120") lwidth(none)) ///
       (rbar lo_p_aging hi_p_aging date, barwidth(0.9) color("192 80 77") lwidth(none)) ///
       (rbar lo_n_aging hi_n_aging date, barwidth(0.9) color("192 80 77") lwidth(none)) ///
       (rbar lo_p_withn hi_p_withn date, barwidth(0.9) color("237 177 32") lwidth(none)) ///
       (rbar lo_n_withn hi_n_withn date, barwidth(0.9) color("237 177 32") lwidth(none)) ///
       (line demp_y date, lcolor(black) lwidth(medthick) cmissing(n)) ///
       (line dlf_y date, lcolor("31 73 125") lpattern(dash) cmissing(n)) ///
       if date >= tm(2016m1), ///
    xline(`jans', lcolor(gs12) lpattern(shortdash)) yline(0, lcolor(black)) ///
    ylabel(, angle(horizontal) format(%9.0fc) labsize(small)) ytitle("Thousands, vs same month a year earlier", size(small)) xtitle("") ///
    xlabel(`=tm(2016m1)'(12)`=tm(2026m1)', format(%tmCY) labsize(small)) xsize(10) ysize(6.5) ///
    text(4500 `=tm(2021m1)' "Pandemic months" "omitted", size(small) color(gs8)) ///
    legend(order(1 "Population growth" 3 "Aging mix" 5 "Within-age behavior" 8 "Net labor force change" 7 "Employment change") rows(2) size(small) span) ///
    title("The aging drag on the labor force, 12-month changes", span) ///
    note("Source: BLS CPS, not seasonally adjusted, 7 age groups, midpoint shift-share. Dotted lines mark January population-control months." ///
         "Mar 2020 to Dec 2021 omitted (pandemic). Oct 2025 household survey not collected (shutdown), so Oct 2025 and Oct 2026 are missing.", size(vsmall) span) ///
    name(main, replace)
savefig 06_rolling_yoy, caption("12-month labor force change 2016-2026: population, aging, within-age vs employment") tags(treadmill wolfers aging) star
* average aging drag by year (Nov values) for the log
gen yr = year(dofm(date))
di as txt _n "Average 12-month aging-mix effect on the labor force, by year (thousands):"
tabstat aging_y popg_y withn_y demp_y if yr >= 2016, by(yr) statistics(mean) format(%9.0fc) nototal
restore
