*===============================================================================================
* File:      07_immigration.do
* Purpose:   Compare Census-measured immigration with what the CPS implies; rerun the 06 split under 2026 immigration scenarios.
* Inputs:    data/clean/bls_monthly.dta, data/raw/census/NST-EST2025-ALLDATA.csv, data/raw/census/nim_2026_scenarios.csv
* Outputs:   data/clean/census_components.dta; output/tables/07a-07c; figures 07_*
* Supports:  Findings F13-F14; immigration row of post Chart 2
*            Post: Substack, Dec 9, 2026 ("Spent a Tuesday Night Trying to Prove Justin Wolfers Wrong")
* Author:    Travis A. Tatman
* Date:      Dec 8, 2026
*===============================================================================================
* and how the 06 labor-force story shifts under 2026 immigration scenarios.
*
* WHY: CPS population totals are benchmarked to Census projections (Vintage 2025, set in Jan 2026)
* and carried forward month by month. CPS does not measure 2026 immigration. If immigration
* really stalled in 2026, CPS counts people who never arrived ("phantom" adults).
*
* METHOD
*  1. Census components (Vintage 2025, US row): net international migration (NIM) by
*     July-to-July year, 2020-2025 -> data/clean/census_components.dta, 07a table.
*  2. CPS-implied foreign-born 16+ growth = n_pop_fb Nov 2026 - Nov 2025 (about +1.1M).
*     Implied NIM = (that growth + foreign-born adult deaths) / adult share.
*  3. Scenario adult foreign-born growth = NIM_2026 x 0.85 (ASSUMPTION: share of net migrants
*     age 16+) - 200k (ASSUMPTION: deaths among foreign-born adults per year; ~0.4% of ~50M).
*     Scenarios: data/raw/census/nim_2026_scenarios.csv (Census 2025 pace, CBO Jan 2026,
*     zero, Brookings/AEI Dec 2026 high and low).
*  4. Phantom adults = CPS-implied growth - scenario growth. Remove them from Nov 2026, spread
*     across age groups with a recent-migrant age profile (ASSUMPTION: 16-19 5%, 20-24 15%,
*     25-34 35%, 35-44 25%, 45-54 15%, 55-64 5%, 65+ 0%). Main version: phantoms carry their age
*     group's own LFPR and EPOP, so within-age rates are unchanged (the all-ages foreign-born
*     LFPR of ~66% includes foreign-born 65+ and would understate young migrants' participation,
*     pushing the within-age term up artificially). Variant ur_fbrates: phantoms carry the
*     all-ages foreign-born LFPR/EPOP instead. Variant aging_prop: phantoms spread in proportion
*     to population instead of the migrant age profile.
*  5. Rerun the 06 midpoint decomposition Nov25 -> Nov26 (population growth / aging mix /
*     within-age) and recompute U-3.
*  6. Immigration slowdown = (scenario 16+ population growth - 2023-24 pace) x avg LFPR,
*     where the 2023-24 pace = CPS 16+ population growth Nov 2023 -> Nov 2024.
*     Shortfall vs that pace = slowdown + aging + within-age = dLF - pace x avg LFPR.
* Timing caveat: Census years run July-June; the CPS window is Nov-Nov. Treat scenario NIM as
* the Nov 2025-Nov 2026 flow.
* All levels in thousands, NSA.

* ---------------------------------------------------------------
* 1. Census components
* ---------------------------------------------------------------
preserve
import delimited using "$RAW/census/NST-EST2025-ALLDATA.csv", clear
keep if sumlev == 10
keep name popestimate2020-popestimate2025 npopchg_2020-npopchg_2025 births2020-births2025 ///
     deaths2020-deaths2025 naturalchg2020-naturalchg2025 internationalmig2020-internationalmig2025
reshape long popestimate npopchg_ births deaths naturalchg internationalmig, i(name) j(year)
rename npopchg_ npopchg
foreach v in popestimate npopchg births deaths naturalchg internationalmig {
    replace `v' = `v' / 1000
}
label var year "Year ending July 1"
label var popestimate "US resident population, July 1 (thous)"
label var npopchg "Population change over year to July 1 (thous)"
label var births "Births (thous)"
label var deaths "Deaths (thous)"
label var naturalchg "Natural increase (thous)"
label var internationalmig "Net international migration (thous)"
note: Census Vintage 2025 national components of change; 2020 is a partial year (Apr-Jul 2020).
save "$CLEAN/census_components.dta", replace
export delimited using "$TAB/07a_census_components.csv", replace
di as txt _n "07a. Census Vintage 2025 components of change (thousands, years to July 1)"
format popestimate %12.0fc
format npopchg births deaths naturalchg internationalmig %9.0fc
list year popestimate npopchg births deaths naturalchg internationalmig, noobs abbrev(16)
forvalues y = 2021/2025 {
    quietly summarize internationalmig if year == `y', meanonly
    local nim`y' = r(mean)
}
restore
hl "07a_census" "nim_2024" `nim2024'
hl "07a_census" "nim_2025" `nim2025'

* ---------------------------------------------------------------
* 2. CPS inputs at Nov 2025 (0) and Nov 2026 (1)
* ---------------------------------------------------------------
use "$CLEAN/bls_monthly.dta", clear
local G 1619 2024 2534 3544 4554 5564 65p
local t0 = tm(2025m11)
local t1 = tm(2026m11)
local adultshare 0.85
local fbdeaths 200
* recent-migrant age profile (assumption, sums to 1)
local a1619 0.05
local a2024 0.15
local a2534 0.35
local a3544 0.25
local a4554 0.15
local a5564 0.05
local a65p  0

capture program drop at
program define at, rclass
    args v t
    quietly summarize `v' if date == `t', meanonly
    return scalar v = r(mean)
end

foreach t in 0 1 {
    local P`t' = 0
    foreach g of local G {
        at n_pop_`g' `t`t''
        local p`t'_`g' = r(v)
        at n_lf_`g' `t`t''
        local l`t'_`g' = r(v)
        at n_emp_`g' `t`t''
        local e`t'_`g' = r(v)
        local P`t' = `P`t'' + `p`t'_`g''
    }
}
foreach v in n_pop_fb n_lf_fb n_emp_fb {
    foreach t in 0 1 {
        at `v' `t`t''
        local `v'`t' = r(v)
    }
}
local dfb = `n_pop_fb1' - `n_pop_fb0'
local lfpr_fb = `n_lf_fb1' / `n_pop_fb1'
local epop_fb = `n_emp_fb1' / `n_pop_fb1'
local nim_cps = (`dfb' + `fbdeaths') / `adultshare'

* 2023-24 pace of CPS 16+ population growth (7-group total)
local pace = 0
foreach g of local G {
    at n_pop_`g' `=tm(2024m11)'
    local pace = `pace' + r(v)
    at n_pop_`g' `=tm(2023m11)'
    local pace = `pace' - r(v)
}
di as txt _n "CPS foreign-born 16+ growth Nov25->Nov26: " %9.0fc `dfb' "k  -> implied NIM " %9.0fc `nim_cps' "k"
di as txt "Foreign-born LFPR " %5.1f 100*`lfpr_fb' "%, EPOP " %5.1f 100*`epop_fb' "%"
di as txt "2023-24 pace of CPS 16+ population growth (Nov23->Nov24): " %9.0fc `pace' "k"
hl "07b_cps" "fb_pop_growth_nov25_nov26" `dfb'
hl "07b_cps" "implied_nim_2026" `nim_cps'
hl "07b_cps" "pop_growth_pace_2023_24" `pace'

* ---------------------------------------------------------------
* 3. Scenarios
* ---------------------------------------------------------------
preserve
import delimited using "$RAW/census/nim_2026_scenarios.csv", clear varnames(1) stringcols(1 3 4)
local ns = _N
forvalues i = 1/`ns' {
    local sname`i' = scenario[`i']
    local snim`i'  = nim_thousands[`i']
    local ssrc`i'  = source[`i']
}
restore
* scenario 0 = CPS as published
local sname0 "CPS as published"
local snim0 = `nim_cps'
local ssrc0 "BLS CPS foreign-born population (LNU00073395), implied"

* decomposition for one set of Nov 2026 groups held in locals q1_g (pop), m1_g (lf), f1_g (emp)
capture program drop dec7
program define dec7, rclass
    args G
    local P0 = 0
    local P1 = 0
    local L0 = 0
    local L1 = 0
    local E0 = 0
    local E1 = 0
    foreach g of local G {
        local P0 = `P0' + ${p0_`g'}
        local P1 = `P1' + ${q1_`g'}
        local L0 = `L0' + ${l0_`g'}
        local L1 = `L1' + ${m1_`g'}
        local E0 = `E0' + ${e0_`g'}
        local E1 = `E1' + ${f1_`g'}
    }
    local Pm = (`P0' + `P1') / 2
    local Lr = (`L0'/`P0' + `L1'/`P1') / 2
    local aging = 0
    local withn = 0
    foreach g of local G {
        local s0 = ${p0_`g'} / `P0'
        local s1 = ${q1_`g'} / `P1'
        local r0 = ${l0_`g'} / ${p0_`g'}
        local r1 = ${m1_`g'} / ${q1_`g'}
        local aging = `aging' + `Pm' * (`s1' - `s0') * (`r0' + `r1') / 2
        local withn = `withn' + `Pm' * (`s0' + `s1') / 2 * (`r1' - `r0')
    }
    return scalar popg = (`P1' - `P0') * `Lr'
    return scalar aging = `aging'
    return scalar withn = `withn'
    return scalar dlf = `L1' - `L0'
    return scalar demp = `E1' - `E0'
    return scalar dpop = `P1' - `P0'
    return scalar lr = `Lr'
    return scalar ur1 = 100 * (`L1' - `E1') / `L1'
    return scalar P1 = `P1'
end
foreach g of local G {
    global p0_`g' = `p0_`g''
    global l0_`g' = `l0_`g''
    global e0_`g' = `e0_`g''
}

tempname pb pc
tempfile tb tc
postfile `pb' int sid str24 scenario nim adult_growth phantom pop16_nov26 ur_nov26 str244 source using `tb'
postfile `pc' int sid str24 scenario popg aging withn dlf demp dpop slowdown aging_prop ///
    shortfall sh_slowdown sh_aging sh_within ur_nov26 ur_fbrates using `tc'
forvalues i = 0/`ns' {
    local nim = `snim`i''
    local adult = `nim' * `adultshare' - `fbdeaths'
    local ph = cond(`i' == 0, 0, `dfb' - `adult')
    if `i' == 0 local adult = `dfb'
    * main: recent-migrant age profile
    * variant: all-ages foreign-born rates
    foreach g of local G {
        global q1_`g' = `p1_`g'' - `ph' * `a`g''
        global m1_`g' = `l1_`g'' - `ph' * `a`g'' * `lfpr_fb'
        global f1_`g' = `e1_`g'' - `ph' * `a`g'' * `epop_fb'
    }
    dec7 "`G'"
    local ur_fb = r(ur1)
    * main: age group's own rates
    foreach g of local G {
        global q1_`g' = `p1_`g'' - `ph' * `a`g''
        global m1_`g' = `l1_`g'' - `ph' * `a`g'' * `l1_`g'' / `p1_`g''
        global f1_`g' = `e1_`g'' - `ph' * `a`g'' * `e1_`g'' / `p1_`g''
    }
    dec7 "`G'"
    local popg = r(popg)
    local aging = r(aging)
    local withn = r(withn)
    local dlf = r(dlf)
    local demp = r(demp)
    local dpop = r(dpop)
    local lr = r(lr)
    local ur1 = r(ur1)
    local P1s = r(P1)
    * robustness: phantoms spread in proportion to Nov 2026 population
    foreach g of local G {
        local w = `p1_`g'' / `P1'
        global q1_`g' = `p1_`g'' - `ph' * `w'
        global m1_`g' = `l1_`g'' - `ph' * `w' * `l1_`g'' / `p1_`g''
        global f1_`g' = `e1_`g'' - `ph' * `w' * `e1_`g'' / `p1_`g''
    }
    dec7 "`G'"
    local aging_prop = r(aging)
    local slow = (`dpop' - `pace') * `lr'
    local short = `slow' + `aging' + `withn'
    post `pb' (`i') ("`sname`i''") (`nim') (`adult') (`ph') (`P1s') (`ur1') ("`ssrc`i''")
    post `pc' (`i') ("`sname`i''") (`popg') (`aging') (`withn') (`dlf') (`demp') (`dpop') (`slow') ///
        (`aging_prop') (`short') (100*`slow'/`short') (100*`aging'/`short') (100*`withn'/`short') (`ur1') (`ur_fb')
    local tag = strtoname(lower("`sname`i''"))
    hl "07c_`tag'" "nim" `nim'
    hl "07c_`tag'" "phantom_adults" `ph'
    hl "07c_`tag'" "popg" `popg'
    hl "07c_`tag'" "aging" `aging'
    hl "07c_`tag'" "withn" `withn'
    hl "07c_`tag'" "dlf" `dlf'
    hl "07c_`tag'" "slowdown_vs_2023_24" `slow'
    hl "07c_`tag'" "share_slowdown_pct" 100*`slow'/`short'
    hl "07c_`tag'" "share_aging_pct" 100*`aging'/`short'
    hl "07c_`tag'" "ur_nov26" `ur1'
    hl "07c_`tag'" "ur_nov26_fbrates" `ur_fb'
}
postclose `pb'
postclose `pc'

use `tb', clear
export delimited using "$TAB/07b_scenarios.csv", replace
di as txt _n "07b. 2026 immigration scenarios (thousands; U-3 NSA %)"
format nim adult_growth phantom pop16_nov26 %9.0fc
format ur_nov26 %6.2f
list sid scenario nim adult_growth phantom pop16_nov26 ur_nov26, noobs abbrev(14)

use `tc', clear
label var popg "Population growth (k)"
label var aging "Aging mix (k)"
label var withn "Within-age behavior (k)"
label var dlf "Net labor force change (k)"
label var slowdown "Immigration slowdown vs 2023-24 pace (k)"
label var aging_prop "Aging mix if phantoms spread by population (k)"
label var shortfall "LF shortfall vs 2023-24 pace (k)"
label var ur_fbrates "U-3 if phantoms carry all-ages foreign-born rates"
export delimited using "$TAB/07c_decomp_by_scenario.csv", replace
di as txt _n "07c. Labor-force change Nov25->Nov26 by scenario (thousands) and shares of the shortfall vs 2023-24 pace (%)"
format popg aging withn dlf demp dpop slowdown aging_prop shortfall %9.0fc
format sh_* %6.1f
format ur_nov26 ur_fbrates %6.2f
list scenario popg aging withn dlf slowdown shortfall, noobs abbrev(12)
list scenario sh_slowdown sh_aging sh_within aging_prop ur_nov26 ur_fbrates, noobs abbrev(12)
tempfile dc
save `dc'

* ---------------------------------------------------------------
* 4. Figures
* ---------------------------------------------------------------
* 4.1 Census NIM 2021-2025 vs CPS-implied 2026 vs scenarios
use `tb', clear
gen x = 7.6 + sid if sid > 0
replace x = 6.3 if sid == 0
gen str24 lab = scenario
keep x nim lab sid
tempfile sc
save `sc'
clear
set obs 5
gen x = _n
gen nim = .
gen str24 lab = ""
gen sid = -1
forvalues y = 2021/2025 {
    replace nim = `nim`y'' in `=`y'-2020'
    replace lab = "`y'" in `=`y'-2020'
}
append using `sc'
replace nim = nim / 1000
gen vlab = string(nim, "%4.2f")
gen ylab = cond(nim >= 0, nim + 0.08, nim - 0.08)
local xl
forvalues i = 1/`=_N' {
    local xx = x[`i']
    local ll = lab[`i']
    if sid[`i'] == 2 local ll "CBO Jan 2026"
    if sid[`i'] == 1 local ll "Census 2025 pace"
    if sid[`i'] == 4 local ll "Brookings high"
    if sid[`i'] == 5 local ll "Brookings low"
    if sid[`i'] == 0 local ll "CPS-implied"
    local xl `xl' `xx' "`ll'"
}
twoway (bar nim x if sid == -1, barwidth(0.7) color("31 73 125")) ///
       (bar nim x if sid == 0, barwidth(0.7) color("192 80 77")) ///
       (bar nim x if sid > 0, barwidth(0.7) fcolor("31 73 125%25") lcolor("31 73 125") lpattern(dash)) ///
       (scatter ylab x if nim >= 0, msymbol(none) mlabel(vlab) mlabpos(12) mlabcolor(black) mlabsize(small)) ///
       (scatter ylab x if nim < 0, msymbol(none) mlabel(vlab) mlabpos(6) mlabcolor(black) mlabsize(small)), ///
    xlabel(`xl', angle(35) labsize(small) noticks) xtitle("") ///
    ylabel(-1(0.5)3, angle(horizontal) format(%3.1f)) ytitle("Net international migration (millions)") ///
    yline(0, lcolor(black)) xline(5.65 6.95, lcolor(gs12) lpattern(dot)) ///
    text(3.45 3 "Census, measured (year to July 1)", size(small) placement(c)) ///
    text(3.45 6.3 "2026", size(small) placement(c)) text(3.45 10.6 "2026 scenarios", size(small) placement(c)) ///
    legend(off) yscale(range(-1.2 3.6)) ///
    title("Immigration fell by half by 2025. The jobs survey assumes it kept going.", size(medium) span) ///
    xsize(10) ysize(6.5) ///
    note("Sources: Census Vintage 2025 components of change (NIM, July-June years). CPS-implied 2026 = (foreign-born 16+ growth Nov25-Nov26" ///
         "+ `fbdeaths'k foreign-born adult deaths) / `adultshare' adult share of migrants (assumptions). Scenarios: Census 2025 pace carried forward;" ///
         "CBO Demographic Outlook Jan 2026 (570k); Brookings/AEI Dec 2026 update range (-340k to -890k); zero is illustrative.", size(vsmall) span) ///
    name(main, replace)
savefig 07_nim_census_vs_cps, caption("Census net immigration 2021-2025 vs CPS-implied 2026 vs 2026 scenarios") tags(immigration census wolfers) star

* 4.2 Decomposition by scenario
use `dc', clear
keep sid scenario popg aging withn dlf
rename (popg aging withn dlf) (v1 v2 v3 v4)
reshape long v, i(sid scenario) j(m)
label define mlab 1 "Population growth" 2 "Aging mix" 3 "Within-age behavior" 4 "Net labor force"
label values m mlab
gen order = sid
graph hbar (asis) v, over(m, gap(5)) over(scenario, sort(order) label(labsize(small))) asyvars ///
    bar(1, color("74 144 120")) bar(2, color("192 80 77")) bar(3, color("230 150 140")) bar(4, color("31 73 125")) ///
    ytitle("Thousands of people, Nov 2025 to Nov 2026") ylabel(, format(%9.0fc) angle(horizontal) labsize(small)) ///
    yline(0, lcolor(black)) legend(rows(1) size(small) span) ///
    title("How the labor-force story shifts if immigration really stalled", span) ///
    subtitle("Change in the labor force split into population, aging and behavior, by 2026 immigration scenario", size(small) span) ///
    xsize(10) ysize(7) ///
    note("Source: BLS CPS (NSA, 7 age groups, midpoint shift-share) with 'phantom' adults removed from Nov 2026: CPS-implied foreign-born growth minus" ///
         "scenario growth (NIM x `adultshare' - `fbdeaths'k deaths), spread with a recent-migrant age profile (mostly 20-44) at their age group's own" ///
         "LFPR/EPOP. Scenarios: Census 2025 pace, CBO Jan 2026, zero, Brookings/AEI Dec 2026 range.", size(vsmall) span) ///
    name(main, replace)
savefig 07_lf_decomp_scenarios, caption("Labor-force decomposition Nov25-Nov26 under 2026 immigration scenarios") tags(immigration treadmill wolfers) star

* 4.3 U-3 by scenario
use `dc', clear
gsort -sid
gen y = _n
local yl
forvalues i = 1/`=_N' {
    local yy = y[`i']
    local ll = scenario[`i']
    local yl `yl' `yy' "`ll'"
}
gen vlab = string(ur_nov26, "%4.2f")
twoway (scatter y ur_nov26 if sid > 0, msymbol(O) msize(large) mcolor("31 73 125") mlabel(vlab) mlabpos(12) mlabcolor("31 73 125")) ///
       (scatter y ur_nov26 if sid == 0, msymbol(D) msize(large) mcolor(black) mlabel(vlab) mlabpos(12) mlabcolor(black)), ///
    ylabel(`yl', angle(horizontal) noticks labsize(small)) yscale(range(0.4 `=_N+0.6')) ytitle("") ///
    xscale(range(3 4.5)) xlabel(3(0.25)4.5, format(%4.2f)) xtitle("U-3 unemployment rate, Nov 2026 (%, NSA)") ///
    legend(off) title("Unemployment barely moves under any immigration scenario", span) ///
    subtitle("U-3 is a ratio, so the population assumption mostly cancels out", span) ///
    xsize(10) ysize(6) ///
    note("Source: BLS CPS, NSA, 7 age groups. Each scenario removes the 'phantom' foreign-born adults (CPS-implied minus scenario growth)" ///
         "at their age group's own LFPR and EPOP, then recomputes U-3. Using the all-ages foreign-born rates instead (LFPR `=string(100*`lfpr_fb', "%4.1f")'%," ///
         "EPOP `=string(100*`epop_fb', "%4.1f")'%) moves U-3 by at most a few hundredths.", size(vsmall) span) ///
    name(main, replace)
savefig 07_ur_scenarios, caption("U-3 Nov 2026 under 2026 immigration scenarios (robust to population assumption)") tags(immigration wolfers) star
