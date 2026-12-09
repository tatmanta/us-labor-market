*===============================================================================================
* File:      08_causes.do
* Purpose:   Probabilistic decomposition of the U-3 drop into causes (10,000 Monte Carlo draws, fixed seed).
* Inputs:    data/clean/bls_monthly.dta, output/tables/06b, 07b, 07c
* Outputs:   output/tables/08_causes_summary.csv, data/clean/08_draws.dta; figures 08_*
* Supports:  Finding F15; post Chart 2 (aging -0.38, immigration -0.31, fewer layoffs -0.27, fewer starting to look -0.08, population growth +0.54)
*            Post: Substack, Dec 9, 2026 ("Spent a Tuesday Night Trying to Prove Justin Wolfers Wrong")
* Author:    Travis A. Tatman
* Date:      Dec 9, 2026
*===============================================================================================
*
* FRAMEWORK
*   Identity: UR = 1 - E/LF, so  dUR ~= (1 - URbar) x (dlnLF - dlnE).
*   We make it exact with a per-draw scale s = dUR / (dlnLF - dlnE), so contributions sum to dUR exactly.
*   dlnLF is split in proportion to the 06 pieces (popg + aging + withn = dLF, all NSA, 7 age groups):
*     contribution_k = s x dlnLF x piece_k / dLF        (LF pieces)
*     contribution_E = s x (-dlnE)                       (employment)
*   The NSA change (4.32 -> 3.78) is then scaled to the SA change (4.54 -> 4.03, from SA levels) so the
*   waterfall runs on the headline numbers. Shares are unaffected by that scaling.
*
* UNCERTAIN PIECES (priors are globals below; change them and rerun this file)
*   Raw pp pieces (negative lowers U-3), after the phantom adjustment to both LF and E:
*     A = aging (real part), R = Jan 2026 re-weighting (statistical), I = immigration shortfall vs the
*     2023-24 population pace, P = trend population growth at that pace, W = within-age exits,
*     Emp = -(1-U) dlnE.   Total = Emp + P + I + A + R + W.
*   Supply-linked jobs: J_ret = -(1-theta) A (jobs that left with retirees), J_imm = -kappa I (jobs
*     immigrants would have brought or created). Demand = Emp - J_ret - J_imm.
*   Jan 2026 controls: R (LF side of the statistical part of the step) is netted against its employment
*     counterpart J_ctrl so that R_net = R + J_ctrl ~ U($RNET_LO,$RNET_HI) pp (assumption; BLS table not fetchable).
*     Demand = Emp - J_ret - J_imm - J_ctrl.
*   Displayed rows: theta A ; (1-kappa) I ; P ; Demand ; W ; R_net ; survey noise.  These sum to the total.
*   theta : share of jobs vacated by retirees that get refilled (Beta prior).
*   kappa : share of the immigration shortfall's lost labor that would have come with its own jobs
*           (immigrants as job creators, Wolfers' point). Beta prior.
*   phi   : share of the Jan 2026 population-control step's aging (-990k, ~63% of the aging effect)
*           that is real aging. (1 - phi) x step goes to "Jan 2026 population re-weighting (statistical)".
*   NIM   : 2026 net immigration, Uniform over the published range [-890, 570]k (Brookings/AEI low to CBO;
*           sources in data/raw/census/nim_2026_scenarios.csv). The 07 phantom-adult adjustment is applied
*           through linear fits of the 07c scenario results on phantom adults (popg, aging, withn, demp, and
*           the 2023-24-pace benchmark). Population growth is then split into "at the 2023-24 pace" (up)
*           and "Immigration slowdown vs. 2023-24 pace" (down); the two sum to actual population growth.
*   within: within-age exits Uniform between the 06 excluding-step (-126k) and full-year (-170k) values.
*           The difference from the full-year value is moved to the re-weighting row, so dLF is unchanged.
*   noise : CPS sampling error on the over-the-year change, N(0, 0.12 pp), added to the total and shown
*           as its own "Survey noise" row.
*   Older unemployed leaving the count (<= 0.05 pp, see 05) sits inside the aging and within-age rows.
*
* Every draw: sum of rows = drawn total (asserted).
* Outputs: 08_causes_waterfall, 08_causes_forest, 08_theta_sensitivity (theta x kappa heatmap); 08_causes_summary.csv; 08_draws.dta

* ---------------- priors (edit here) ----------------
global NDRAWS      10000
global SEED        20261208
global THETA_A     2          // theta ~ Beta(A, B)
global THETA_B     2
global KAPPA_A     2          // kappa ~ Beta(A, B)
global KAPPA_B     2
global PHI_LO      0.3        // phi ~ Uniform(LO, HI)
global PHI_HI      1
global NIM_LO      -890       // NIM_2026 ~ Uniform(LO, HI), thousands
global NIM_HI      570
global ADULT_SHARE 0.85       // same assumptions as 07
global FB_DEATHS   200
global NOISE_SD    0.12       // pp
global RNET_LO     -0.05      // net U-3 effect of the statistical part of the Jan 2026 population controls ~ U(LO, HI), pp
global RNET_HI     0.05       //   BLS normally reports ~0.0-0.1 effect of January controls on U-3; the BLS Jan 2026
                              //   control-effects table could not be fetched (bls.gov 403), so this is an assumption.
* ----------------------------------------------------

* ---------- 1. Baseline levels (NSA 7-group totals, SA endpoints) ----------
use "$CLEAN/bls_monthly.dta", clear
local t0 = tm(2025m11)
local t1 = tm(2026m11)
egen LFs = rowtotal(n_lf_1619 n_lf_2024 n_lf_2534 n_lf_3544 n_lf_4554 n_lf_5564 n_lf_65p), missing
egen Es  = rowtotal(n_emp_1619 n_emp_2024 n_emp_2534 n_emp_3544 n_emp_4554 n_emp_5564 n_emp_65p), missing
foreach v in LFs Es unemp lf {
    quietly summarize `v' if date == `t0', meanonly
    local `v'0 = r(mean)
    quietly summarize `v' if date == `t1', meanonly
    local `v'1 = r(mean)
}
local ursa0 = 100 * `unemp0' / `lf0'
local ursa1 = 100 * `unemp1' / `lf1'
local dsa = `ursa1' - `ursa0'
di as txt "NSA 7-group LF " %9.0fc `LFs0' " -> " %9.0fc `LFs1' ";  E " %9.0fc `Es0' " -> " %9.0fc `Es1'
di as txt "SA U-3 from levels: " %5.3f `ursa0' " -> " %5.3f `ursa1' "  (change " %6.3f `dsa' ")"

* ---------- 2. Jan-step and excluding-step pieces from 06 ----------
import delimited using "$TAB/06b_lf_decomposition.csv", clear varnames(1)
local step_aging = aging[2]
local withn_full = withn[1]
local withn_xstep = withn[3]
di as txt "Jan step aging " %7.1f `step_aging' "k; within full " %7.1f `withn_full' "k, excl. step " %7.1f `withn_xstep' "k"

* ---------- 3. Linear fits of the 07 scenario results on phantom adults ----------
import delimited using "$TAB/07b_scenarios.csv", clear varnames(1) stringcols(2 8)
keep sid phantom adult_growth
tempfile b
save `b'
quietly summarize adult_growth if sid == 0, meanonly
local cps_adult = r(mean)
import delimited using "$TAB/07c_decomp_by_scenario.csv", clear varnames(1) stringcols(2)
merge 1:1 sid using `b', nogenerate
gen bench = popg - slowdown
foreach v in popg aging withn demp bench {
    quietly regress `v' phantom
    local a_`v' = _b[_cons]
    local b_`v' = _b[phantom]
    di as txt "`v' = " %8.2f `a_`v'' " + " %7.4f `b_`v'' " x phantom   (R2 " %5.3f e(r2) ")"
}

* ---------- 4. Monte Carlo ----------
clear
set type double
set obs $NDRAWS
set seed $SEED
gen draw = _n
gen theta = rbeta($THETA_A, $THETA_B)
gen kappa = rbeta($KAPPA_A, $KAPPA_B)
gen phi   = runiform($PHI_LO, $PHI_HI)
gen nim   = runiform($NIM_LO, $NIM_HI)
gen phantom = `cps_adult' - (nim * $ADULT_SHARE - $FB_DEATHS)
foreach v in popg aging withn demp bench {
    gen `v' = `a_`v'' + `b_`v'' * phantom
}
gen withn_draw = runiform(min(`withn_xstep', `withn_full'), max(`withn_xstep', `withn_full'))
gen dlf = popg + aging + withn
gen LF1 = `LFs0' + dlf
gen E1  = `Es0' + demp
gen d_nsa = 100 * ((1 - E1 / LF1) - (1 - `Es0' / `LFs0'))
gen dlnlf = ln(LF1 / `LFs0')
gen dlne  = ln(E1 / `Es0')
gen s = d_nsa / (dlnlf - dlne)
gen r = `dsa' / d_nsa                       // NSA -> SA scaling

* raw pieces in thousands of labor force
gen k_R = (1 - phi) * `step_aging' + (withn - withn_draw)
gen k_A = aging - (1 - phi) * `step_aging'
gen k_W = withn_draw
gen k_P = bench
gen k_I = popg - bench
* raw pp contributions (SA-scaled)
foreach p in R A W P I {
    gen c_`p' = r * s * dlnlf * k_`p' / dlf
}
gen c_Emp = r * s * (-dlne)
* supply-linked jobs and demand
gen j_ret  = -(1 - theta) * c_A
gen j_imm  = -kappa * c_I
* Jan 2026 controls cut LF and E together: net the statistical row like theta.
* R_net ~ U(RNET_LO, RNET_HI); its employment counterpart J_ctrl comes out of Demand.
gen r_net  = runiform($RNET_LO, $RNET_HI)
gen j_ctrl = r_net - c_R
* displayed rows
gen c_tread  = theta * c_A
gen c_immnet = (1 - kappa) * c_I
gen c_pace   = c_P
gen c_demand = c_Emp - j_ret - j_imm - j_ctrl
gen c_within = c_W
gen c_stat   = r_net
gen c_noise = rnormal(0, $NOISE_SD)
gen total   = `dsa' + c_noise
egen rowsum = rowtotal(c_tread c_immnet c_pace c_demand c_within c_stat c_noise)
gen gap = abs(rowsum - total)
quietly summarize gap
di as txt "max |sum of rows - total| = " %12.2e r(max)
assert r(max) < 1e-8
egen rawsum = rowtotal(c_Emp c_P c_I c_A c_R c_W)
gen gap2 = abs(rawsum - `dsa')
quietly summarize gap2
assert r(max) < 1e-8

* shares of the (noise-free) drop, in percent of the drop: positive = helped pull U-3 down
foreach p in tread immnet pace demand within stat {
    gen sh_`p' = 100 * c_`p' / `dsa'
}
* single largest downward contributor (most negative row, excluding noise)
gen str8 largest = ""
gen double mn = 0
foreach p in tread immnet pace demand within stat {
    replace largest = "`p'" if c_`p' < mn
    replace mn = c_`p' if c_`p' < mn
}
label var theta "Share of retiree-vacated jobs refilled"
label var kappa "Share of immigrant labor that brings its own jobs"
label var phi "Share of Jan 2026 step aging that is real"
label var nim "2026 net immigration draw (k)"
label var c_A "Raw: real aging (pp)"
label var c_I "Raw: immigration shortfall vs 2023-24 pace (pp)"
label var c_Emp "Raw: employment change (pp)"
label var c_tread "Aging/retirement, net of jobs that left with retirees (pp)"
label var c_immnet "Immigration slowdown, net of jobs immigrants would have created (pp)"
label var c_pace "Normal growth in working-age population (pp)"
label var c_demand "Employers kept workers (fewer layoffs), net of slower hiring (pp)"
label var c_within "Fewer people starting to look for work, within age groups (pp)"
label var c_stat "Jan 2026 re-weighting (statistical, net) (pp)"
label var c_noise "Survey noise (pp)"
save "$CLEAN/08_draws.dta", replace

* ---------- 5. Summary table ----------
tempname pf
tempfile summ
postfile `pf' int ord str80 row median p5 p25 p75 p95 share_med share_p5 share_p95 p_largest using `summ'
local ord 0
foreach p in tread immnet pace demand within stat noise {
    local ++ord
    local lab : variable label c_`p'
    local lab = subinstr("`lab'", " (pp)", "", .)
    _pctile c_`p', p(5 25 50 75 95)
    local q5 = r(r1)
    local q25 = r(r2)
    local q50 = r(r3)
    local q75 = r(r4)
    local q95 = r(r5)
    if "`p'" != "noise" {
        _pctile sh_`p', p(5 50 95)
        local s5 = r(r1)
        local s50 = r(r2)
        local s95 = r(r3)
        quietly count if largest == "`p'"
        local pl = r(N) / _N
    }
    else {
        local s5 = .
        local s50 = .
        local s95 = .
        local pl = .
    }
    post `pf' (`ord') ("`lab'") (`q50') (`q5') (`q25') (`q75') (`q95') (`s50') (`s5') (`s95') (`pl')
    hl "08_causes" "`p'_median_pp" `q50'
    hl "08_causes" "`p'_p5_pp" `q5'
    hl "08_causes" "`p'_p95_pp" `q95'
    if "`p'" != "noise" hl "08_causes" "`p'_p_largest" `pl'
}
postclose `pf'
hl "08_causes" "sa_ur_nov25" `ursa0'
hl "08_causes" "sa_ur_nov26" `ursa1'

* means of the raw supply pieces for the theta x kappa heatmap
quietly summarize c_A
local A_mean = r(mean)
quietly summarize c_I
local I_mean = r(mean)

use `summ', clear
format median p5 p25 p75 p95 %7.3f
format share_* %6.1f
format p_largest %5.2f
list row median p5 p95 share_med p_largest, noobs abbrev(12) sep(0)
export delimited using "$TAB/08_causes_summary.csv", replace

* ---------- 6. Figure 1: waterfall (horizontal) ----------
* order: upward pushers first, then downward causes from largest to smallest, noise, then the end bar
gen byte up = median > 0 & row != "Survey noise"
gen byte isnoise = row == "Survey noise"
gen sortkey = cond(up, -1e6 + median * -1, cond(isnoise, 1e6, median))
sort sortkey
gen step = _n + 1
local nst = _N
set obs `=_N + 2'
replace step = 1 in `=_N - 1'
replace row = "U-3, Nov 2025 (SA)" in `=_N - 1'
replace step = `nst' + 2 in `=_N'
replace row = "U-3, Nov 2026 (SA)" in `=_N'
sort step
gen double start = .
gen double stop = .
replace start = 3 in 1
replace stop = `ursa0' in 1
forvalues i = 2/`=`nst' + 1' {
    replace start = stop[`i' - 1] in `i'
    replace stop = start + median in `i'
}
local endmed = stop[`nst' + 1]
replace start = 3 in `=_N'
replace stop = `ursa1' in `=_N'
gen double w5  = start + p5
gen double w95 = start + p95
gen double w25 = start + p25
gen double w75 = start + p75
replace w5 = . if inlist(step, 1, `nst' + 2)
replace w95 = . if inlist(step, 1, `nst' + 2)
replace w25 = . if inlist(step, 1, `nst' + 2)
replace w75 = . if inlist(step, 1, `nst' + 2)
gen str12 vlab = cond(inlist(step, 1, `nst' + 2), string(stop, "%4.2f") + "%", ///
    cond(median >= 0, "+", "") + string(median, "%5.2f"))
gen double labx = cond(inlist(step, 1, `nst' + 2), stop, max(w95, w5, start, stop))
replace labx = max(start, stop) if missing(labx)
gen ypos = -step
* shorter axis labels for the waterfall (full names in the forest plot and the summary table)
gen str60 wlab = row
replace wlab = "Aging/retirement (net of jobs that left)" if strpos(row, "Aging/retirement")
replace wlab = "Immigration slowdown (net of jobs created)" if strpos(row, "Immigration slowdown")
replace wlab = "Fewer layoffs, net of slower hiring" if strpos(row, "Employers kept")
replace wlab = "Fewer people starting to look for work" if strpos(row, "Fewer people starting")
replace wlab = "Jan 2026 re-weighting (statistical)" if strpos(row, "re-weighting")
replace wlab = "Normal working-age population growth" if strpos(row, "Normal growth")
local ylab ""
forvalues i = 1/`=_N' {
    local ylab `"`ylab' `=-step[`i']' "`=wlab[`i']'""'
}
local resid = `endmed' - `ursa1'
di as txt "Sum of medians lands at " %5.3f `endmed' " vs actual " %5.3f `ursa1' " (gap " %6.3f `resid' ")"
twoway (rbar start stop ypos if inlist(step, 1, `nst' + 2), horizontal barwidth(0.7) color(gs10)) ///
    (rbar start stop ypos if median > 0 & !inlist(step, 1, `nst' + 2), horizontal barwidth(0.7) color("200 80 80")) ///
    (rbar start stop ypos if median <= 0 & !inlist(step, 1, `nst' + 2), horizontal barwidth(0.7) color("30 70 120")) ///
    (rspike w5 w95 ypos, horizontal lcolor(black) lwidth(thin)) ///
    (rspike w25 w75 ypos, horizontal lcolor(black) lwidth(thick)) ///
    (scatter ypos labx, msymbol(none) mlabel(vlab) mlabpos(3) mlabcolor(black) mlabsize(small)), ///
    ylabel(`ylab', angle(0) labsize(small) noticks nogrid) ytitle("") ///
    xlabel(3(0.5)5.5, format(%3.1f)) xscale(range(3 5.7)) xtitle("Unemployment rate (%), SA") ///
    legend(off) ///
    title("What pulled unemployment from 4.5% to 4.0%?") ///
    subtitle("Median contribution and 90% range under stated assumptions") ///
    note("Bars: median contribution (pp). Thin whiskers: 90% range; thick: 50% range. Red pushed U-3 up, blue pulled it down." ///
         "From U-3 = 1 - E/LF. Aging is net of jobs that left with retirees (refill share theta ~ Beta($THETA_A,$THETA_B))." ///
         "Immigration is net of jobs immigrants would have created (kappa ~ Beta($KAPPA_A,$KAPPA_B))." ///
         "Fewer layoffs, net of slower hiring = employment change beyond those supply-linked jobs (flows: lower job-to-unemployment rate)." ///
         "Jan 2026 re-weighting: real share phi ~ U($PHI_LO,$PHI_HI); statistical part netted of its job counterpart (net ~ U($RNET_LO,$RNET_HI) pp, assumed)." ///
         "2026 immigration ~ U($NIM_LO,$NIM_HI)k. NSA 7-group contributions scaled to the SA change." ///
         "Older unemployed leaving the count (<= 0.05 pp) sits inside the aging and within-age rows." "Medians need not add exactly." ///
         "Ranges reflect the stated assumptions, not frequentist probabilities; priors set at the top of 08_causes.do.", size(vsmall)) ///
    xsize(11) ysize(6) name(main, replace)
savefig 08_causes_waterfall, caption("Waterfall: median contribution of each cause to U-3 4.5 -> 4.0, 90% ranges, Monte Carlo") tags(causes wolfers) star

* ---------- 7. Figure 2: forest plot of shares + P(largest) ----------
use `summ', clear
drop if row == "Survey noise"
gsort -share_med
gen ypos = -_n
* 50% range for shares (ord matches the posting order in section 5)
preserve
use "$CLEAN/08_draws.dta", clear
local i 0
foreach p in tread immnet pace demand within stat {
    local ++i
    _pctile sh_`p', p(25 75)
    local s25_`i' = r(r1)
    local s75_`i' = r(r2)
}
restore
gen s25 = .
gen s75 = .
forvalues i = 1/6 {
    replace s25 = `s25_`i'' if ord == `i'
    replace s75 = `s75_`i'' if ord == `i'
}
gen str24 plab = "P(largest) = " + string(p_largest, "%4.2f")
gen labx = 170
local ylab ""
forvalues i = 1/`=_N' {
    local ylab `"`ylab' `=ypos[`i']' "`=row[`i']'""'
}
twoway (rspike share_p5 share_p95 ypos, horizontal lcolor(gs8) lwidth(thin)) ///
    (rspike s25 s75 ypos, horizontal lcolor("30 70 120") lwidth(vthick)) ///
    (scatter ypos share_med, msymbol(O) mcolor(black)) ///
    (scatter ypos labx, msymbol(none) mlabel(plab) mlabpos(3) mlabcolor(black) mlabsize(small)), ///
    ylabel(`ylab', angle(0) labsize(small) noticks nogrid) ytitle("") ///
    xline(0, lcolor(black)) xlabel(-150(50)150) xscale(range(-180 260)) ///
    xtitle("Share of the 0.5 pp drop (%); negative = pushed U-3 up") legend(off) ///
    title("Which causes are likely doing the work?") ///
    subtitle("Share of the drop: median (dot), 50% range (thick), 90% range (thin)") ///
    note("P(largest) = share of draws in which that cause is the single largest downward contributor (survey noise excluded)." ///
         "Ranges reflect the stated assumptions, not frequentist probabilities; priors set at the top of 08_causes.do.", size(vsmall)) ///
    xsize(11) ysize(5.5) graphregion(margin(l+2 r+4)) name(main, replace)
savefig 08_causes_forest, caption("Forest plot: each cause's share of the U-3 drop with 50/90% ranges and P(largest contributor)") tags(causes wolfers) star

* ---------- 8. Figure 3: theta x kappa heatmap of the supply-side share ----------
* supply-side share of the drop = (theta x A + (1 - kappa) x I) / total drop, at the mean A and I across draws
clear
set obs 441
gen theta = mod(_n - 1, 21) / 20
gen kappa = floor((_n - 1) / 21) / 20
gen supply = 100 * (theta * `A_mean' + (1 - kappa) * `I_mean') / `dsa'
gen demand = 100 - supply
quietly summarize supply
di as txt "supply-side share ranges " %5.1f r(min) " to " %5.1f r(max) "% of the drop"
local sh_med = 100 * (0.5 * `A_mean' + 0.5 * `I_mean') / `dsa'
local sh_max = 100 * (`A_mean' + `I_mean') / `dsa'
hl "08_causes" "supply_share_at_prior_median" `sh_med'
hl "08_causes" "supply_share_theta1_kappa0" `sh_max'
hl "08_causes" "supply_share_theta0_kappa1" 0
gen pt_t = 0.5 in 1
gen pt_k = 0.5 in 1
gen str8 ptlab = string(`sh_med', "%3.0f") + "%" in 1
twoway (contour supply kappa theta, ccuts(0(25)300) crule(linear) scolor("240 244 250") ecolor("20 50 100") ///
        zlabel(0(50)300, format(%3.0f)) ztitle("Supply-side share of the drop (%)")) ///
    (scatter pt_k pt_t, msymbol(X) msize(large) mcolor("200 80 80") mlabel(ptlab) mlabpos(1) mlabcolor("200 80 80") mlabsize(medium)), ///
    xtitle("theta: share of retirees' jobs refilled") ///
    ytitle("kappa: immigrant labor with its own jobs", margin(r+4)) ///
    xlabel(0(0.2)1, format(%3.1f)) ylabel(0(0.2)1, format(%3.1f) angle(0)) ///
    legend(off) ///
    title("How much of the drop is supply (aging + immigration)?") ///
    subtitle("Depends on two unknowns. X = prior median (theta 0.5, kappa 0.5)") ///
    note("Supply-side share = (theta x aging + (1 - kappa) x immigration shortfall) / total drop, at mean aging and immigration effects." ///
         "Over 100% means supply alone would have cut U-3 by more than it fell; normal population growth and weak hiring offset it." ///
         "theta is measurable with IPUMS-CPS matched panels; kappa needs evidence on immigrant job creation." ///
         "Ranges reflect the stated assumptions, not frequentist probabilities; priors set at the top of 08_causes.do.", size(vsmall)) ///
    xsize(9) ysize(6.5) name(main, replace)
savefig 08_theta_sensitivity, caption("theta x kappa heatmap: supply-side (aging + immigration, net of their own jobs) share of the U-3 drop") tags(causes wolfers aging immigration) star
set type float
