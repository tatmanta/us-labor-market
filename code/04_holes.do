*===============================================================================================
* File:      04_holes.do
* Purpose:   Look for strain the stock measures hide: two 4% economies (2017-19 vs 2024-26), age bands, duration, hires.
* Inputs:    data/clean/bls_monthly.dta
* Outputs:   output/tables/04_1_two_4pct_economies.csv, 04_5_reasons_duration.csv; figures 04_*
* Supports:  Findings F7-F8
*            Post: Substack, Dec 9, 2026 ("Spent a Tuesday Night Trying to Prove Justin Wolfers Wrong")
* Author:    Travis A. Tatman
* Date:      Dec 8, 2026
*===============================================================================================
use "$CLEAN/bls_monthly.dta", clear
summarize date, meanonly
local last = r(max)
local lastlab : di %tm `last'

* ---------------------------------------------------------------
* (1) Two "4% economies": months with U-3 in [3.8, 4.2]
*     2017-2019 vs 2024-latest. Means only; monthly values are
*     autocorrelated, so treat differences as descriptive.
* ---------------------------------------------------------------
gen era = .
replace era = 1 if inrange(year, 2017, 2019) & inrange(ur, 3.8, 4.2)
replace era = 2 if inrange(year, 2024, 2026) & inrange(ur, 3.8, 4.2)
label define era 1 "2017-19" 2 "2024-26"
label values era era
count if era == 1
local n1 = r(N)
count if era == 2
local n2 = r(N)
hl "04-1 two 4% economies" "months 2017-19" `n1'
hl "04-1 two 4% economies" "months 2024-26" `n2'

tempname pe
postfile `pe' str40 measure str70 label mean_2017_19 mean_2024_26 diff pct_diff using "$TAB/04_1_two_4pct_economies.dta", replace
foreach v in ur dur_mean dur_med ltu_share jf_rate exitn_rate ratio_un_ue sep_rate jolts_hires jolts_quits jolts_openings jolts_layoffs pt_econ_share nilf_want nilf_want_share u6_gap epop_2554 lfpr_2554 sh_loser sh_reent {
    quietly summarize `v' if era == 1, meanonly
    local a = r(mean)
    quietly summarize `v' if era == 2, meanonly
    local b = r(mean)
    local lab : variable label `v'
    post `pe' ("`v'") ("`lab'") (`a') (`b') (`b' - `a') (100 * (`b' - `a') / `a')
}
postclose `pe'
preserve
use "$TAB/04_1_two_4pct_economies.dta", clear
format mean_* diff pct_diff %8.2f
list measure mean_* diff pct_diff, sep(0) noobs abbreviate(20)
export delimited using "$TAB/04_1_two_4pct_economies.csv", replace
foreach i of numlist 1/`=_N' {
    if inlist(measure[`i'], "dur_mean", "dur_med", "ltu_share", "jf_rate", "exitn_rate", "jolts_hires", "jolts_quits", "ratio_un_ue") {
        hl "04-1 two 4% economies `=measure[`i']'" "2017-19 mean" mean_2017_19[`i']
        hl "04-1 two 4% economies `=measure[`i']'" "2024-26 mean" mean_2024_26[`i']
    }
}
erase "$TAB/04_1_two_4pct_economies.dta"
restore

* ---------------------------------------------------------------
* (2) Inside the prime-age average: age bands and sex
* ---------------------------------------------------------------
twoway (tsline epop_2534 if date >= tm(2019m1), lcolor(black)) ///
       (tsline epop_3544 if date >= tm(2019m1), lcolor(gs7) lpattern(dash)) ///
       (tsline epop_4554 if date >= tm(2019m1), lcolor(gs11) lpattern(longdash)), ///
    title("Employment-population ratio inside the prime-age band") ///
    ytitle("Percent") xtitle("") legend(order(1 "25-34" 2 "35-44" 3 "45-54") rows(1)) ///
    note("Seasonally adjusted. Source: BLS CPS.")
graph export "$FIG/04_2a_prime_age_bands.png", replace width(1800)
twoway (tsline epop_2554m if date >= tm(2019m1), lcolor(black)) ///
       (tsline epop_2554w if date >= tm(2019m1), lcolor(gs9) lpattern(dash)), ///
    title("Prime-age employment-population ratio by sex") ///
    ytitle("Percent") xtitle("") legend(order(1 "Men 25-54" 2 "Women 25-54") rows(1))
graph export "$FIG/04_2b_prime_age_sex.png", replace width(1800)

* Trend since 2023m1 for each band (Newey-West)
gen t_yrs = (date - tm(2023m1)) / 12
foreach v in epop_2534 epop_3544 epop_4554 epop_2554m epop_2554w lfpr_4554 {
    quietly newey `v' t_yrs if date >= tm(2023m1), lag(6) force
    hl "04-2 trend since 2023m1 `v'" "slope pp/yr" _b[t_yrs]
    hl "04-2 trend since 2023m1 `v'" "SE" _se[t_yrs]
}

* ---------------------------------------------------------------
* (3) Duration mix of the unemployed
* ---------------------------------------------------------------
egen udur_tot = rowtotal(u_lt5 u_5_14 u_15_26 u_27p)
gen c1 = 100 * u_lt5 / udur_tot
gen c2 = c1 + 100 * u_5_14 / udur_tot
gen c3 = c2 + 100 * u_15_26 / udur_tot
gen c4 = 100
twoway (area c4 date, color(gs3)) (area c3 date, color(gs7)) (area c2 date, color(gs11)) (area c1 date, color(gs14)) ///
    if date >= tm(2015m1), ///
    title("Unemployed by duration") ytitle("% of unemployed") xtitle("") ///
    legend(order(4 "<5 wks" 3 "5-14 wks" 2 "15-26 wks" 1 "27+ wks") rows(1)) ///
    note("Seasonally adjusted. Oct 2025 not collected. Source: BLS CPS.")
graph export "$FIG/04_3_duration_mix.png", replace width(1800)
twoway (tsline dur_med if date >= tm(2000m1), lcolor(black)) (tsline dur_mean if date >= tm(2000m1), lcolor(gs9) lpattern(dash)), ///
    title("Weeks unemployed") ytitle("Weeks") xtitle("") legend(order(1 "Median" 2 "Mean") rows(1))
graph export "$FIG/04_3b_duration_weeks.png", replace width(1800)

* ---------------------------------------------------------------
* (4) Hires rate vs unemployment rate by era
* ---------------------------------------------------------------
gen era5 = .
replace era5 = 1 if inrange(date, tm(2001m1), tm(2007m12))
replace era5 = 2 if inrange(date, tm(2008m1), tm(2019m12))
replace era5 = 3 if inrange(date, tm(2020m1), tm(2021m12))
replace era5 = 4 if inrange(date, tm(2022m1), tm(2023m12))
replace era5 = 5 if date >= tm(2024m1)
twoway (scatter jolts_hires ur if era5 == 1, mcolor(gs12) msize(small)) ///
       (scatter jolts_hires ur if era5 == 2, mcolor(gs9) msize(small)) ///
       (scatter jolts_hires ur if era5 == 4, mcolor(gs5) msize(small)) ///
       (connected jolts_hires ur if era5 == 5, mcolor(black) lcolor(black) msize(small)), ///
    title("Hires rate vs unemployment rate") ///
    subtitle("Same unemployment rate, slower hiring in 2024-26?") ///
    ytitle("JOLTS hires rate, %") xtitle("U-3, %") ///
    legend(order(1 "2001-07" 2 "2008-19" 3 "2022-23" 4 "2024-26") rows(1)) ///
    note("2020-21 omitted. Source: BLS JOLTS, CPS.")
graph export "$FIG/04_4_hires_vs_ur.png", replace width(1800)

* ---------------------------------------------------------------
* (5) Why people are unemployed
* ---------------------------------------------------------------
twoway (tsline sh_loser if date >= tm(2015m1), lcolor(black)) ///
       (tsline sh_reent if date >= tm(2015m1), lcolor(gs7) lpattern(dash)) ///
       (tsline sh_leaver if date >= tm(2015m1), lcolor(gs10) lpattern(shortdash)) ///
       (tsline sh_newent if date >= tm(2015m1), lcolor(gs12) lpattern(dot)), ///
    title("Unemployed by reason") ytitle("% of unemployed") xtitle("") ///
    legend(order(1 "Job losers" 2 "Reentrants" 3 "Job leavers" 4 "New entrants") rows(1))
graph export "$FIG/04_5_reasons.png", replace width(1800)

tempname pr
postfile `pr' str12 month sh_loser sh_leaver sh_reent sh_newent ltu_share dur_med using "$TAB/04_5_reasons_duration.dta", replace
foreach m in 2019m11 2023m11 2025m11 `lastlab' {
    local t = tm(`m')
    foreach v in sh_loser sh_leaver sh_reent sh_newent ltu_share dur_med {
        quietly summarize `v' if date == `t', meanonly
        local `v' = r(mean)
    }
    post `pr' ("`m'") (`sh_loser') (`sh_leaver') (`sh_reent') (`sh_newent') (`ltu_share') (`dur_med')
}
postclose `pr'
preserve
use "$TAB/04_5_reasons_duration.dta", clear
format sh_* ltu_share dur_med %6.1f
list, noobs sep(0)
export delimited using "$TAB/04_5_reasons_duration.csv", replace
erase "$TAB/04_5_reasons_duration.dta"
restore
