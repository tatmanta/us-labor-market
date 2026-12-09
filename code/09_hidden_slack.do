*===============================================================================================
* File:      09_hidden_slack.do
* Purpose:   Job-quality measures U-3 does not count: multiple jobholding, gig proxy, involuntary part time, household vs payroll.
* Inputs:    data/clean/bls_monthly.dta
* Outputs:   output/tables/09_*.csv; figures 09_*
* Supports:  Finding F16
*            Post: Substack, Dec 9, 2026 ("Spent a Tuesday Night Trying to Prove Justin Wolfers Wrong")
* Author:    Travis A. Tatman
* Date:      Dec 8, 2026
*===============================================================================================
*
* U-3 and the employment rate count a person as employed after ONE hour of paid work in the
* survey week (any job, gig, cash, self-employment). Multiple jobholders count once. So job
* quality, side jobs and gig work never show up in U-3; they show up only in measures like these:
*   multiple jobholding, unincorporated self-employment (gig proxy), part time for economic
*   reasons, full-time share, household (people) vs payroll (jobs) employment, weekly hours.
*
* Measurement issues to test in the IPUMS phase (not testable with published aggregates):
*   1. Gig/informal underreporting: people often don't call gig tasks "work". That puts them in
*      unemployed or not-in-labor-force, so it biases U-3 UP, not down. It can't explain the drop.
*   2. Weighting by nativity: CPS weights to Census totals by age/sex/race/Hispanic origin, not
*      birthplace. If Census overstates recent young immigrants (07: "phantom" adults), those
*      cells get too much weight, which could prop up the prime-age EPOP slightly.
*   3. Survey nonresponse: CPS response has fallen for years and immigrant response may have
*      dropped in 2025-26. If struggling people answer less, EPOP is biased up.
*   4. The 1-hour rule: a shift from full-time careers to part-time/gig work leaves EPOP flat.
*      A prime-age full-time EPOP would test this directly, but BLS publishes no SA full-time
*      series for 25-54 (LNS12500060 does not exist), so (d) is left to IPUMS.
*
* New series (one BLS query, 2017-2026): LNS12026619/20, LNS12027714, LNS12500000, LNS12600000,
* LNS12032200, CES0000000001, CES0500000002. Oct 2025 CPS is missing (shutdown).

use "$CLEAN/bls_monthly.dta", clear
summarize date, meanonly
local last = r(max)
local lastlab : di %tm `last'

* ---------- derived shares ----------
gen selfemp_share = 100 * selfemp_uninc / emp
gen ptecon_share  = 100 * pt_econ / emp
gen ft_share      = 100 * emp_ft / (emp_ft + emp_pt)
label var multijob_rate "Multiple jobholding rate (% of employed)"
label var selfemp_share "Self-employed unincorporated (% of employed)"
label var ptecon_share  "Part time for economic reasons (% of employed)"
label var ft_share      "Usually full time (% of employed)"
label var ces_hours     "CES avg weekly hours, private (SA)"

* ---------- (a) trend chart vs 2017-19 average ----------
foreach v in multijob_rate selfemp_share ptecon_share ft_share {
    quietly summarize `v' if inrange(year, 2017, 2019), meanonly
    local base_`v' = r(mean)
    gen b_`v' = `base_`v''
    quietly summarize `v' if date == `last', meanonly
    local now_`v' = r(mean)
    hl "09a `v'" "2017-19 avg" `base_`v''
    hl "09a `v'" "`lastlab'" `now_`v''
}
local opts "xtitle("") tlabel(2017m1(24)2025m1, format(%tmCCYY)) ylabel(, angle(horizontal)) legend(off) xline(`=tm(2020m3)', lcolor(gs13))"
twoway (tsline multijob_rate if date >= tm(2017m1), lcolor(navy)) ///
       (tsline b_multijob_rate if date >= tm(2017m1), lcolor(gs10) lpattern(dash)), ///
       title("Multiple jobholding rate", size(medium)) ytitle("% of employed") `opts' name(g1, replace) nodraw
twoway (tsline selfemp_share if date >= tm(2017m1), lcolor(navy)) ///
       (tsline b_selfemp_share if date >= tm(2017m1), lcolor(gs10) lpattern(dash)), ///
       title("Self-employed, unincorporated (gig proxy)", size(medium)) ytitle("% of employed") `opts' name(g2, replace) nodraw
twoway (tsline ptecon_share if date >= tm(2017m1), lcolor(navy)) ///
       (tsline b_ptecon_share if date >= tm(2017m1), lcolor(gs10) lpattern(dash)), ///
       title("Part time for economic reasons", size(medium)) ytitle("% of employed") `opts' name(g3, replace) nodraw
twoway (tsline ft_share if date >= tm(2017m1), lcolor(navy)) ///
       (tsline b_ft_share if date >= tm(2017m1), lcolor(gs10) lpattern(dash)), ///
       title("Usually full time", size(medium)) ytitle("% of employed") `opts' name(g4, replace) nodraw
graph combine g1 g2 g3 g4, rows(2) name(main, replace) ///
    title("What the 4% doesn't count: job quality, 2017-`=year(dofm(`last'))'") ///
    note("Solid: monthly, SA. Dashed: 2017-19 average. Gray line: March 2020." ///
         "All four count as 'employed' in U-3 (1 hour of paid work). Source: BLS CPS. Oct 2025 missing (shutdown).")
savefig 09_job_quality, caption("Multiple jobholding, gig proxy, involuntary part time, full-time share vs 2017-19") tags(hidden_slack) star
drop b_*

* ---------- (b) household vs payroll employment, indexed to Jan 2023 ----------
foreach v in emp ces_emp {
    quietly summarize `v' if date == tm(2023m1), meanonly
    gen i_`v' = 100 * `v' / r(mean)
}
gen hh_minus_ces = emp - ces_emp
label var hh_minus_ces "Household employed minus payroll jobs (thous)"
twoway (tsline i_emp if date >= tm(2023m1), lcolor(navy)) ///
       (tsline i_ces_emp if date >= tm(2023m1), lcolor(maroon) lpattern(dash)), ///
    name(main, replace) ylabel(, angle(horizontal)) xtitle("") ytitle("Index, Jan 2023 = 100") ///
    xline(`=tm(2025m1)' `=tm(2026m1)', lcolor(gs12) lpattern(shortdash)) ///
    legend(order(1 "Household survey (people employed)" 2 "Payroll survey (jobs)") rows(1) position(6)) ///
    title("People employed vs jobs on payrolls") ///
    note("Household survey counts each person once; payroll counts jobs, so a person with two jobs counts twice." ///
         "Household levels jump at January population controls (dotted lines). Source: BLS CPS and CES, SA.")
savefig 09_household_vs_payroll, caption("CPS employed vs CES payroll jobs, indexed Jan 2023") tags(hidden_slack) star
foreach t in 2023m1 2025m11 2026m11 {
    quietly summarize hh_minus_ces if date == tm(`t'), meanonly
    if r(N) hl "09b household minus payroll (thous)" "`t'" r(mean)
    quietly summarize ces_hours if date == tm(`t'), meanonly
    if r(N) hl "09b CES avg weekly hours" "`t'" r(mean)
}
quietly summarize ces_emp if date == tm(2025m11), meanonly
local c0 = r(mean)
quietly summarize ces_emp if date == `last', meanonly
hl "09b payroll jobs change (thous)" "2025m11 to `lastlab'" "(r(mean) - `c0')"

* ---------- (c) two-4% economies, extended ----------
gen era = .
replace era = 1 if inrange(year, 2017, 2019) & inrange(ur, 3.8, 4.2)
replace era = 2 if inrange(year, 2024, 2026) & inrange(ur, 3.8, 4.2)
tempname pe
tempfile t4
postfile `pe' str20 measure str60 label mean_2017_19 mean_2024_26 diff now using `t4', replace
foreach v in multijob_rate selfemp_share ptecon_share ft_share ces_hours hh_minus_ces {
    quietly summarize `v' if era == 1, meanonly
    local a = r(mean)
    quietly summarize `v' if era == 2, meanonly
    local b = r(mean)
    quietly summarize `v' if date == `last', meanonly
    local n = r(mean)
    local lab : variable label `v'
    post `pe' ("`v'") ("`lab'") (`a') (`b') (`b' - `a') (`n')
}
postclose `pe'
preserve
use `t4', clear
format mean_* diff now %9.2f
list measure mean_* diff now, sep(0) noobs abbrev(20)
export delimited using "$TAB/09_two_4pct_hidden_slack.csv", replace
forvalues i = 1/`=_N' {
    hl "09c two-4% `=measure[`i']'" "2017-19 mean" mean_2017_19[`i']
    hl "09c two-4% `=measure[`i']'" "2024-26 mean" mean_2024_26[`i']
}
restore

* ---------- monthly table for the viewer ----------
preserve
keep if date >= tm(2017m1)
keep date multijob multijob_rate selfemp_uninc selfemp_share pt_econ ptecon_share emp_ft emp_pt ft_share emp ces_emp hh_minus_ces ces_hours
export delimited using "$TAB/09_hidden_slack_monthly.csv", replace datafmt
restore
