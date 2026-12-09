*===============================================================================================
* File:      14_post_charts.do
* Purpose:   Stata drafts of post Charts 1-4 (the published versions are drawn in R by code/r/post_charts.R).
* Inputs:    data/clean/bls_monthly.dta, output/tables/08_causes_summary.csv, 10d_ft_epop_monthly.csv
* Outputs:   output/figures/post/tatman_0[1-4]_*.png
* Supports:  Post Charts 1-4 (Stata drafts)
*            Post: Substack, Dec 9, 2026 ("Spent a Tuesday Night Trying to Prove Justin Wolfers Wrong")
* Author:    Travis A. Tatman
* Date:      Dec 9, 2026
*===============================================================================================
*
* Static PNGs for Substack: no hover/tooltip layer is possible, so every value a reader needs
* is a direct label or in the subtitle/footnote. Style follows the dataviz method:
*   - title = takeaway (left), subtitle = what is plotted + units (gray), source bottom-left
*   - white canvas, no boxes, solid hairline horizontal grid, no dashed lines, no dual axes
*   - color by job: blue #257de0 = lowered unemployment / single series; red #ec4647 = raised;
*     gray #9c9c9c = offset/reference; second series orange #f47230 (direct-labeled, since it
*     sits under 3:1 contrast on white). Labels in text inks (#191919 / #666666), never series colors.
*   - palette validated: node validate_palette.js "#257de0,#ec4647" --mode light -> all pass;
*     "#257de0,#f47230" -> pass with contrast WARN on orange (relief = direct labels, used in P4).
* Size: Substack's column is 728 px, so export at 2x: width(1456) at xsize 7.28 in (200 px/in),
*   so 1 pt = 2.78 px. Tick/label text 10 pt (~28 px), titles 16 pt (~44 px).
* Reads finished results only (no new estimation). Numbers are unchanged from 08 / 10 / 11.
* Output: output/figures/post/P1..P4 .png, branded copies in output/figures/post/branded/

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
global CURRENT_DO "14_post_charts.do"
capture mkdir "$FIG/post"

local oldscheme = c(scheme)
set scheme ttpost
* Font: Helvetica Neue (Lato and Inter are not installed). Set here only and restored at the end,
* so earlier charts keep Stata's default Helvetica. Titles use the Bold weight.
graph set window fontface "Helvetica Neue"
local TF "Helvetica Neue Bold"

* house colors and text inks
local blue   "37 125 224"
local red    "236 70 71"
local orange "244 114 48"
local gray   "156 156 156"
local band   "243 243 243"
local ink    "25 25 25"
local ink2   "102 102 102"

* Layout (structure modeled on Platypus Economics charts; our own palette and branding):
*   top, one left edge: bold title (takeaway) / regular subtitle (mechanism) / italic gray units line
*   bottom-left: footnote line 1 here (what's plotted + caveat). brand_fig.py adds line 2
*   ("Chart: Travis Tatman • Source: ... • Created: ...") under it and the teal logo bottom-right (no URL).
*   Keep footnote line 1 under ~90 characters so the logo has a clear corner.
local W  "xsize(7.28) ysize(5)"
local GR "graphregion(color(white) lcolor(white) margin(l+2 r+4 t+3 b+2)) plotregion(color(white) lcolor(white) lwidth(none))"
local TT "size(17pt) color("`ink'") pos(11) ring(8) justification(left) span margin(b+1)"
local ST "size(12pt) color("`ink'") pos(11) ring(7) justification(left) span margin(b+0.5)"
local UT "size(10.5pt) color("`ink2'") pos(11) ring(6) justification(left) span margin(b+4)"
local NT "size(8.5pt) color("`ink2'") pos(7) ring(7) justification(left) span margin(t+4)"
local TK "labsize(10pt) labcolor("60 60 60") nogrid"
local TKY "labsize(10pt) labcolor("60 60 60") grid"

* ================================================================ P1 prime-age EPOP
use "$CLEAN/bls_monthly.dta", clear
keep if date >= tm(2015m1)
quietly summarize date, meanonly
local last = r(max)
quietly summarize epop_2554 if date == `last', meanonly
local lastv : display %4.1f r(mean)
local lastlab : display %tmMon_CCYY `last'
gen hi = 82.5 if date >= tm(2023m1)
gen lo = 68   if date >= tm(2023m1)
gen lab = "{bf:`lastv'%}" if date == `last'
twoway (rarea hi lo date, color("`band'") lwidth(none)) ///
       (line epop_2554 date, lcolor("`blue'") lwidth(medthin) cmissing(n)) ///
       (scatter epop_2554 date if date == `last', msymbol(O) msize(1.6) mcolor("`blue'") ///
            mlabel(lab) mlabpos(3) mlabgap(1) mlabsize(10pt) mlabcolor("`ink'")), ///
    title(`"{fontface "`TF'":Prime-age employment has held steady}"', `TT') ///
    subtitle("The share of 25–54s with a job has been flat since 2023, near its 2019 peak", `ST') ///
    caption("{it:Share of people aged 25–54 with a job, percent, seasonally adjusted, through `lastlab'}", `UT') ///
    note("Shaded: January 2023 on. Gap: the October 2025 survey was not collected (shutdown).", `NT') ///
    ylabel(68(2)82, angle(0) `TKY' noticks gmax gmin glcolor("230 230 230") glwidth(vthin) glpattern(solid)) ///
    yscale(lcolor("190 190 190") lwidth(vthin) range(68 82.5)) ytitle("") ///
    xlabel(`=tm(2015m1)' "2015" `=tm(2017m1)' "2017" `=tm(2019m1)' "2019" `=tm(2021m1)' "2021" ///
           `=tm(2023m1)' "2023" `=tm(2025m1)' "2025", `TK' noticks) ///
    xscale(range(`=tm(2015m1)' `=tm(2027m6)') lcolor("190 190 190") lwidth(vthin)) xtitle("") ///
    text(81.9 `=tm(2023m3)' "Since 2023", place(e) size(9pt) color("`ink2'")) ///
    legend(off) `GR' `W' name(main, replace)
savefig tatman_01_prime-age-employment, subdir(post) width(1456) caption("Post P1: prime-age EPOP has held steady since 2023") tags(post) star

* ================================================================ P2 ranked causes
import delimited using "$TAB/08_causes_summary.csv", clear varnames(1)
keep if inlist(ord, 1, 2, 3, 4, 5)
gen str60 lab = ""
replace lab = "Aging and retirement"                    if ord == 1
replace lab = "Immigration slowdown"                    if ord == 2
replace lab = "Fewer layoffs (net of slower hiring)"    if ord == 4
replace lab = "Fewer people starting to look"           if ord == 5
replace lab = "Normal population growth"                if ord == 3
* rank the four downward causes by size; offset row sits apart at the bottom
gen absm = abs(median)
gsort -absm
gen y = .
local k = 6
forvalues i = 1/`=_N' {
    if ord[`i'] != 3 {
        replace y = `k' in `i'
        local k = `k' - 1
    }
}
replace y = 1 if ord == 3
* value labels, right-aligned at a fixed column
gen str20 vlab = ""
replace vlab = "{bf:−" + strtrim(string(abs(median), "%4.2f")) + "}" if median < 0
replace vlab = "{bf:+" + strtrim(string(median, "%4.2f")) + "}" if median >= 0
gen xv = 0.98
local ylab ""
forvalues i = 1/`=_N' {
    local ylab `"`ylab' `=y[`i']' "`=lab[`i']'""'
}
twoway (rspike p5 p95 y if ord != 3, horizontal lcolor("`blue'") lwidth(thin)) ///
       (rspike p25 p75 y if ord != 3, horizontal lcolor("`blue'") lwidth(vthick)) ///
       (scatter y median if ord != 3, msymbol(O) msize(2.0) mcolor("`blue'") mlcolor(white) mlwidth(medthin)) ///
       (scatter y median if ord == 3, msymbol(O) msize(2.0) mcolor("`gray'") mlcolor(white) mlwidth(medthin)) ///
       (scatter y xv, msymbol(none) mlabel(vlab) mlabpos(9) mlabgap(0) mlabsize(10pt) mlabcolor("`ink'")), ///
    title(`"{fontface "`TF'":What pulled unemployment from 4.5% to 4.0%}"', `TT') ///
    subtitle("Aging and slower immigration did most of the work", `ST') ///
    caption("{it:Contribution to the change in the unemployment rate, Nov 2025 to Nov 2026, percentage points}", `UT') ///
    note("Dot = median of 10,000 simulations; bars = 50% and 90% ranges. Survey noise: about ±0.2 pts.", `NT') ///
    ylabel(`ylab', angle(0) labsize(10pt) labcolor("`ink'") noticks nogrid) ///
    yscale(noline range(0.4 6.6)) ytitle("") ///
    xlabel(-0.8 "−0.8" -0.6 "−0.6" -0.4 "−0.4" -0.2 "−0.2" 0 "0.0" 0.2 "0.2" 0.4 "0.4" 0.6 "0.6", `TK' grid glcolor("230 230 230") glwidth(vthin) glpattern(solid)) ///
    xscale(range(-0.8 1.0) lcolor("190 190 190") lwidth(vthin)) ///
    xtitle("") ///
    xline(0, lcolor("150 150 150") lwidth(thin)) ///
    yline(1.75, lcolor("230 230 230") lwidth(vthin)) ///
    text(1.45 -0.8 "Offset", place(e) size(9pt) color("`ink2'")) ///
    legend(off) `GR' `W' name(main, replace)
savefig tatman_02_unemployment-drop-causes, subdir(post) width(1456) caption("Post P2: ranked causes of the U-3 drop (simplified 08)") tags(post) star

* ================================================================ P3 layoffs vs job-finding
use "$CLEAN/bls_monthly.dta", clear
tsset date
gen layoff = 100 * f_eu / L.emp
gen find   = 100 * f_ue / L.unemp
foreach v in layoff find {
    gen `v'_ma = (`v' + L.`v' + L2.`v') / 3
    replace `v'_ma = . if inrange(date, tm(2020m3), tm(2021m6))
    quietly summarize `v' if inrange(date, tm(2017m1), tm(2019m12)), meanonly
    local `v'_ref = r(mean)
}
keep if date >= tm(2015m1)
quietly summarize date if !missing(layoff_ma), meanonly
local lastf = r(max)
local lastflab : display %tmMon_CCYY `lastf'
foreach v in layoff find {
    quietly summarize `v'_ma if date == `lastf', meanonly
    local `v'_last = r(mean)
}
local fmt_l "%4.2f"
local fmt_f "%4.1f"
gen lab_l = "{bf:" + strtrim(string(layoff_ma, "`fmt_l'")) + "%}" if date == `lastf'
gen lab_f = "{bf:" + strtrim(string(find_ma,  "`fmt_f'")) + "%}" if date == `lastf'
local XL `"xlabel(`=tm(2015m1)' "2015" `=tm(2018m1)' "2018" `=tm(2021m1)' "2021" `=tm(2024m1)' "2024", `TK' noticks) xscale(range(`=tm(2015m1)' `=tm(2027m6)') lcolor("190 190 190") lwidth(vthin)) xtitle("")"'
local PGR "graphregion(color(white) lcolor(white) margin(l+0 r+2 t+0 b+0)) plotregion(color(white) lcolor(white) lwidth(none))"
local rl : display %4.2f `layoff_ref'
twoway (line layoff_ma date, lcolor("`blue'") lwidth(medthin) cmissing(n)) ///
       (scatter layoff_ma date if date == `lastf', msymbol(O) msize(1.6) mcolor("`blue'") ///
            mlabel(lab_l) mlabpos(3) mlabgap(1) mlabsize(10pt) mlabcolor("`ink'")), ///
    yline(`layoff_ref', lcolor("`gray'") lwidth(thin)) ///
    title(`"{fontface "`TF'":Layoffs into unemployment}"', size(12pt) color("`ink'") pos(11) justification(left) span) ///
    subtitle("% of employed, per month; 2017–19 avg `rl'%", size(10pt) color("`ink2'") pos(11) justification(left) span) ///
    ylabel(0.7(0.1)1.3, angle(0) `TKY' noticks format(%3.1f) glcolor("230 230 230") glwidth(vthin) glpattern(solid)) ///
    yscale(lcolor("190 190 190") lwidth(vthin) range(0.7 1.3)) ytitle("") `XL' legend(off) `PGR' name(p3a, replace) nodraw
local rf : display %4.1f `find_ref'
twoway (line find_ma date, lcolor("`blue'") lwidth(medthin) cmissing(n)) ///
       (scatter find_ma date if date == `lastf', msymbol(O) msize(1.6) mcolor("`blue'") ///
            mlabel(lab_f) mlabpos(3) mlabgap(1) mlabsize(10pt) mlabcolor("`ink'")), ///
    yline(`find_ref', lcolor("`gray'") lwidth(thin)) ///
    title(`"{fontface "`TF'":Unemployed people finding a job}"', size(12pt) color("`ink'") pos(11) justification(left) span) ///
    subtitle("% of unemployed, per month; 2017–19 avg `rf'%", size(10pt) color("`ink2'") pos(11) justification(left) span) ///
    ylabel(20(2)30, angle(0) `TKY' noticks glcolor("230 230 230") glwidth(vthin) glpattern(solid)) ///
    yscale(lcolor("190 190 190") lwidth(vthin) range(20 30)) ytitle("") `XL' legend(off) `PGR' name(p3b, replace) nodraw
graph combine p3a p3b, cols(2) iscale(1) imargin(r+3) ///
    title(`"{fontface "`TF'":Fewer layoffs, slower hiring}"', `TT') ///
    subtitle("Fewer people are losing jobs, but finding one has gotten harder", `ST') ///
    caption("{it:Percent per month, 3-month averages, through `lastflab'; gray line = 2017–19 average}", `UT') ///
    note("Mar 2020–Jun 2021 omitted (pandemic swings). Oct–Nov 2025 flows not published (shutdown).", `NT') ///
    graphregion(color(white) lcolor(white) margin(l+3 r+4 t+3 b+2)) `W' name(main, replace)
savefig tatman_03_layoffs-vs-hiring, subdir(post) width(1456) caption("Post P3: layoff rate down, job-finding rate down vs 2017-19") tags(post) star

* ================================================================ P4 full-time vs headline prime-age EPOP (IPUMS)
import delimited using "$TAB/10d_ft_epop_monthly.csv", clear varnames(1)
rename date sdate
gen date = monthly(sdate, "YM")
drop if missing(date)
format date %tm
tsset date
tsfill
foreach v in epop ft_epop {
    quietly summarize `v' if year(dofm(date)) == 2023, meanonly
    local b_`v' = r(mean)
    forvalues j = 1/11 {
        gen `v'_l`j' = L`j'.`v'
    }
    egen `v'_ma = rowmean(`v' `v'_l*)
    * require at least 11 of the 12 months (one month is missing: Oct 2025)
    egen n_`v' = rownonmiss(`v' `v'_l*)
    replace `v'_ma = . if n_`v' < 11
    gen d_`v' = `v'_ma - `b_`v''
}
keep if date >= tm(2023m12)
quietly summarize date if !missing(d_ft_epop), meanonly
local l4 = r(max)
local l4lab : display %tmMon_CCYY `l4'
quietly summarize d_epop if date == `l4', meanonly
local e4 = r(mean)
quietly summarize d_ft_epop if date == `l4', meanonly
local f4 = r(mean)
gen lab_e = "All jobs " + "{bf:" + cond(d_epop < 0, "−", "+") + strtrim(string(abs(d_epop), "%3.1f")) + "}" if date == `l4'
gen lab_f = "Full-time only " + "{bf:" + cond(d_ft_epop < 0, "−", "+") + strtrim(string(abs(d_ft_epop), "%3.1f")) + "}" if date == `l4'
twoway (line d_epop date, lcolor("`blue'") lwidth(medthin)) ///
       (line d_ft_epop date, lcolor("`orange'") lwidth(medthin)) ///
       (scatter d_epop date if date == `l4', msymbol(O) msize(1.6) mcolor("`blue'") ///
            mlabel(lab_e) mlabpos(3) mlabgap(1.5) mlabsize(10pt) mlabcolor("`ink'")) ///
       (scatter d_ft_epop date if date == `l4', msymbol(O) msize(1.6) mcolor("`orange'") ///
            mlabel(lab_f) mlabpos(3) mlabgap(1.5) mlabsize(10pt) mlabcolor("`ink'")), ///
    title(`"{fontface "`TF'":Fewer prime-age adults in full-time work}"', `TT') ///
    subtitle("All jobs barely moved since 2023; full-time jobs fell much further", `ST') ///
    caption("{it:Share of 25–54s employed, change since the 2023 average, percentage points, 12-month avg}", `UT') ///
    note("Full-time = usually works 35+ hours a week. IPUMS data through `l4lab'.", `NT') ///
    yline(0, lcolor("150 150 150") lwidth(thin)) ///
    ylabel(-0.8 "−0.8" -0.6 "−0.6" -0.4 "−0.4" -0.2 "−0.2" 0 "0.0", angle(0) `TKY' noticks glcolor("230 230 230") glwidth(vthin) glpattern(solid)) ///
    yscale(lcolor("190 190 190") lwidth(vthin) range(-0.8 0.05)) ytitle("") ///
    xlabel(`=tm(2024m1)' "2024" `=tm(2025m1)' "2025" `=tm(2026m1)' "2026", `TK' noticks) ///
    xscale(range(`=tm(2023m12)' `=tm(2027m8)') lcolor("190 190 190") lwidth(vthin)) xtitle("") ///
    legend(off) `GR' `W' name(main, replace)
savefig tatman_04_full-time-work, subdir(post) width(1456) caption("Post P4: full-time prime-age EPOP fell more than headline since 2023 (IPUMS)") tags(post) star

set scheme `oldscheme'
graph set window fontface "Helvetica"
global CURRENT_DO ""
di as result "14_post_charts done: $FIG/post/ (branded copies in $FIG/post/branded/)"
