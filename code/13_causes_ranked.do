*===============================================================================================
* File:      13_causes_ranked.do
* Purpose:   One chart ranking the causes of the U-3 drop, from finished results (no new estimation).
* Inputs:    output/tables/08_causes_summary.csv, 10b, 10g, 11b, 12_headline.csv; data/clean/bls_monthly.dta
* Outputs:   figures 13_causes_ranked.png, 13_causes_ranked_slide.png
* Supports:  Finding F20
*            Post: Substack, Dec 9, 2026 ("Spent a Tuesday Night Trying to Prove Justin Wolfers Wrong")
* Author:    Travis A. Tatman
* Date:      Dec 9, 2026
*===============================================================================================
*
* Reads finished results only (no new estimation):
*   Top block:    08_causes_summary.csv   (Monte Carlo stock decomposition, medians and 50/90% ranges)
*   Middle block: 11b_ustar_decomp.csv    (monthly-flow decomposition of steady-state U-3; "main" window =
*                2025 H2 vs Jun-Nov 2026, 6-month averages; "nov" window = Aug/Sep/Dec 2025 vs Sep-Nov 2026,
*                the closest match to Nov-to-Nov since BLS flows are missing for Oct-Nov 2025)
*   Gray block: mechanisms tested separately that sit INSIDE the left-panel rows (not added on top):
*                12_headline.csv (benefit exhaustion), 10g_multjob_unwinding.csv (second jobs),
*                bls_monthly.dta (older unemployed, upper bound), 10b_exit_reasons.csv (discouraged share)
* Ranking: most to least significant by |median| (survey noise listed last).
* Output: output/figures/13_causes_ranked.png (+ .gph, FIGURES.md row) and 13_causes_ranked_slide.png (1920 wide)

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
global CURRENT_DO "13_causes_ranked.do"

local blue  "30 70 120"
local red   "200 80 80"
local gray  "150 150 150"

* ---------------------------------------------------------------- side numbers for the gray block
* (a) benefit exhaustion, latest 12 months: U-3 lower by stock_pp (point, lo, hi)
import delimited using "$TAB/12_headline.csv", clear varnames(1) stringcols(1 2)
foreach k in point lo hi {
    quietly summarize value if item == "stock_pp_ur_`k'_p2", meanonly
    local ui_`k' = -r(mean)
}
* (b) second jobs going to the unemployed: implied pp and 95% CI
import delimited using "$TAB/10g_multjob_unwinding.csv", clear varnames(1) stringcols(1 3)
quietly summarize value if item == "dUR_implied_pp", meanonly
local mj = r(mean)
quietly summarize value if item == "dUR_implied_pp_lb", meanonly
local mj_a = r(mean)
quietly summarize value if item == "dUR_implied_pp_ub", meanonly
local mj_b = r(mean)
local mj_lo = min(`mj_a', `mj_b')
local mj_hi = max(`mj_a', `mj_b')
* (c) older unemployed leaving the count: upper bound = all of the drop in 55+ unemployed, over the labor force
use "$CLEAN/bls_monthly.dta", clear
quietly summarize unemp_55p if date == tm(2025m11), meanonly
local u55a = r(mean)
quietly summarize unemp_55p if date == tm(2026m11), meanonly
local u55b = r(mean)
quietly summarize lf if date == tm(2026m11), meanonly
local old_lo = 100 * (`u55b' - `u55a') / r(mean)
* (d) discouraged share of prime-age exits from unemployment to out of the labor force
import delimited using "$TAB/10b_exit_reasons.csv", clear varnames(1)
quietly summarize share if band == "25-54" & from == "U" & reason == "Discouraged" & window == "Latest 12 months", meanonly
local disc_now = r(mean)
quietly summarize share if band == "25-54" & from == "U" & reason == "Discouraged" & window == "2017-19", meanonly
local disc_old = r(mean)

* ---------------------------------------------------------------- one chart, three sections on a shared pp axis
* Section 1 (stock view, 08) ranked by |median|; section 2 (flow view, 11) ranked by |contribution|;
* section 3 = mechanisms tested separately (already inside section-1 rows). Headers are y minor labels.

* --- section 2 data first (flows), so its totals are known for the header text
import delimited using "$TAB/11b_ustar_decomp.csv", clear varnames(1)
keep if inlist(window, "main", "nov")
gen str12 grp = rate
replace grp = "ENNE" if inlist(rate, "EN", "NE")
collapse (sum) contrib, by(window grp)
reshape wide contrib, i(grp) j(window) string
gen str60 lab = ""
replace lab = "Fewer layoffs (job to unemployed)"                if grp == "EU"
replace lab = "Fewer people starting to look"                    if grp == "NU"
replace lab = "Job-finding fell (unemployed to job)"             if grp == "UE"
replace lab = "Fewer unemployed gave up"                         if grp == "UN"
replace lab = "Moves between jobs and outside"                   if grp == "ENNE"
assert lab != ""
quietly summarize contribmain
local tot_main = string(r(sum), "%4.2f")
quietly summarize contribnov
local tot_nov = string(r(sum), "%4.2f")
gen double absm = abs(contribmain)
gsort -absm
gen byte sec = 2
gen double median = contribmain
gen double alt = contribnov
gen str70 vlab = string(contribmain, "%4.2f") + " pts"
replace vlab = "+" + vlab if contribmain > 0
replace vlab = vlab + "  (Nov-aligned " + string(contribnov, "%4.2f") + ")"
gen int k = _n
keep sec k lab median alt vlab
tempfile s2
save `s2'

* --- section 1 data (08)
import delimited using "$TAB/08_causes_summary.csv", clear varnames(1)
gen str60 lab = ""
replace lab = "Normal working-age population growth" if strpos(row, "Normal growth")
replace lab = "Aging and retirement"                 if strpos(row, "Aging/retirement")
replace lab = "Immigration slowdown"                 if strpos(row, "Immigration slowdown")
replace lab = "Fewer layoffs, net of slower hiring"  if strpos(row, "Employers kept")
replace lab = "Fewer people starting to look"        if strpos(row, "Fewer people starting")
replace lab = "Jan 2026 population re-weighting"     if strpos(row, "re-weighting")
replace lab = "Survey sampling noise"                if strpos(row, "noise")
assert lab != ""
gen byte isnoise = strpos(row, "noise") > 0
gen double absm = abs(median)
gsort isnoise -absm
gen str90 vlab = string(median, "%4.2f") + " pts"
replace vlab = "+" + vlab + "  (pushed it up)" if median > 0.005 & !isnoise
replace vlab = vlab + "; " + string(share_med, "%3.0f") + "% of drop" if median < -0.005 & !isnoise
replace vlab = vlab + "; biggest in " + string(100 * p_largest, "%2.0f") + "% of draws" if p_largest >= 0.05 & !isnoise
replace vlab = "0.00 pts" if abs(median) < 0.005 & !isnoise
replace vlab = "+/-" + string((p95 - p5) / 2, "%4.2f") + " pts (90% range)" if isnoise
gen byte sec = 1
gen int k = _n
keep sec k lab median p5 p25 p75 p95 vlab isnoise
append using `s2'

* --- section 3 rows
local n3 = 4
set obs `=_N + `n3''
replace sec = 3 if missing(sec)
bysort sec (k): replace k = _n if sec == 3
replace lab = "Benefits running out (in 'start to look')" if sec == 3 & k == 1
replace median = `ui_point' if sec == 3 & k == 1
replace p5 = min(`ui_lo', `ui_hi') if sec == 3 & k == 1
replace p95 = max(`ui_lo', `ui_hi') if sec == 3 & k == 1
replace vlab = string(`ui_point', "%4.2f") + " pts" if sec == 3 & k == 1
replace lab = "Older unemployed retiring (in aging)" if sec == 3 & k == 2
replace p5 = `old_lo' if sec == 3 & k == 2
replace p95 = 0 if sec == 3 & k == 2
replace vlab = "at most " + string(`old_lo', "%4.2f") + " pts" if sec == 3 & k == 2
replace lab = "Second jobs to the unemployed (in layoffs)" if sec == 3 & k == 3
replace median = `mj' if sec == 3 & k == 3
replace p5 = `mj_lo' if sec == 3 & k == 3
replace p95 = `mj_hi' if sec == 3 & k == 3
replace vlab = "+" + string(`mj', "%4.2f") + " pts (range includes 0)" if sec == 3 & k == 3
replace lab = "Discouraged share of prime-age exits" if sec == 3 & k == 4
replace vlab = string(`disc_now', "%3.0f") + "% now, " + string(`disc_old', "%3.0f") + "% in 2017-19" if sec == 3 & k == 4
replace isnoise = 0 if missing(isnoise)

* --- y positions: header, then rows; a gap between sections
quietly count if sec == 1
local n1 = r(N)
quietly count if sec == 2
local n2 = r(N)
local h1 = 1
local h2 = `h1' + `n1' + 1.4
local h3 = `h2' + `n2' + 1.4
gen double ypos = .
replace ypos = `h1' + k if sec == 1
replace ypos = `h2' + k if sec == 2
replace ypos = `h3' + k if sec == 3
local ymax = `h3' + `n3' + 0.7
gen double zero = 0
gen double xtxt = 0.68
gen byte up = median > 0.005 & !isnoise
gen byte dn = median < -0.005 & !isnoise
local ylab ""
forvalues i = 1/`=_N' {
    local ylab `"`ylab' `=ypos[`i']' "`=lab[`i']'""'
}
local yhd `"`h1' "RANKED CAUSES (total -0.51)" `h2' "MONTHLY FLOWS (`tot_main')" `h3' "TESTED SEPARATELY""'

twoway ///
    (rspike p5 p95 ypos if sec == 1 & !isnoise, horizontal lcolor(black) lwidth(thin)) ///
    (rspike p25 p75 ypos if sec == 1 & !isnoise, horizontal lcolor(black) lwidth(vthick)) ///
    (rspike p5 p95 ypos if sec == 1 & isnoise, horizontal lcolor(gs10) lwidth(thin)) ///
    (rspike p25 p75 ypos if sec == 1 & isnoise, horizontal lcolor(gs10) lwidth(vthick)) ///
    (scatter ypos median if sec == 1 & dn, msymbol(O) msize(medlarge) mcolor("`blue'")) ///
    (scatter ypos median if sec == 1 & up, msymbol(O) msize(medlarge) mcolor("`red'")) ///
    (scatter ypos median if sec == 1 & !up & !dn, msymbol(O) msize(medlarge) mcolor(gs10)) ///
    (rbar zero median ypos if sec == 2 & dn, horizontal barwidth(0.6) color("`blue'")) ///
    (rbar zero median ypos if sec == 2 & up, horizontal barwidth(0.6) color("`red'")) ///
    (scatter ypos alt if sec == 2, msymbol(Oh) msize(medium) mcolor(black)) ///
    (rspike p5 p95 ypos if sec == 3, horizontal lcolor("`gray'") lwidth(thick)) ///
    (scatter ypos median if sec == 3, msymbol(O) msize(medium) mcolor("`gray'")) ///
    (scatter ypos xtxt, msymbol(none) mlabel(vlab) mlabpos(3) mlabsize(vsmall) mlabcolor(black)), ///
    yscale(reverse range(0.5 `ymax')) ///
    ylabel(`ylab', angle(0) labsize(vsmall) noticks nogrid) ///
    ymlabel(`yhd', angle(0) labsize(vsmall) labcolor(black) noticks nogrid) ytitle("") ///
    yline(`=`h2' - 0.7' `=`h3' - 0.7', lcolor(gs13) lwidth(thin)) ///
    xline(0, lcolor(gs10)) ///
    xscale(range(-0.75 1.7)) xlabel(-0.6(0.2)0.6, format(%3.1f) labsize(small)) ///
    xtitle("Contribution to the change in unemployment (points; negative = pulled it down)", size(small)) ///
    legend(off) ///
    title("What pulled unemployment from 4.5% to 4.0%?", size(large) color(black) span) ///
    subtitle("It fell because the labor force shrank and layoffs stayed low, not because hiring improved", size(medsmall) color(gs4) span) ///
    note("Top: Monte Carlo decomposition, Nov 2025 to Nov 2026 (4.54% to 4.03%), 10,000 draws. Dot = median; thick bar = 50% range;" ///
         "thin = 90% range. Blue lowered unemployment, red raised it. Aging and immigration are net of the jobs that left with retirees" ///
         "or that immigrants would have created. Shares add to more than 100% because population growth pushed the other way." ///
         "Middle: change implied by monthly flow rates, 2025 H2 vs Jun-Nov 2026 (bars); circles use the months closest to Nov-to-Nov" ///
         "(`tot_nov' pts in total; BLS flows are missing for Oct-Nov 2025). Top and middle are two views of the same drop: do not add them." ///
         "Ranges reflect stated assumptions (priors at the top of 08_causes.do), not frequentist intervals." ///
         "Sources: BLS CPS, IPUMS-CPS, DOL ETA 5159, Census, CBO.", size(vsmall) span) ///
    graphregion(color(white) margin(r+1)) plotregion(margin(t+1 b+1)) ///
    xsize(16) ysize(9) name(main, replace)

savefig 13_causes_ranked, caption("Ranked causes of the U-3 drop 4.5 to 4.0: stock decomposition, monthly flows, and mechanisms tested separately") tags(causes ranked) star
graph export "$FIG/13_causes_ranked_slide.png", width(1920) replace
local py : env HOME
capture confirm file "`py'/.venvs/unemp2026/bin/python"
if !_rc shell "`py'/.venvs/unemp2026/bin/python" "$PROJ/code/brand_fig.py" "$FIG/13_causes_ranked_slide.png"
di as txt "13_causes_ranked done"
