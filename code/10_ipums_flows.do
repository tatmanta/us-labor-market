*===============================================================================================
* File:      10_ipums_flows.do
* Purpose:   IPUMS-CPS microdata: matched monthly flows, exit reasons, refill share, full-time prime-age EPOP, multiple jobs, nativity check.
* Inputs:    IPUMS-CPS extract data/raw/ipums/cps_*.dta (not redistributed; see data/raw/ipums/README.md)
* Outputs:   data/clean/ipums_prepped.dta; output/tables/10a-10g; figures 10_*
* Supports:  Finding F17; post Chart 4 (full-time work), the discouraged-exit share and multiple-job numbers
*            Post: Substack, Dec 9, 2026 ("Spent a Tuesday Night Trying to Prove Justin Wolfers Wrong")
* Author:    Travis A. Tatman
* Date:      Dec 9, 2026
*===============================================================================================
*
* Run by 00_master.do (skipped there when data/clean/ipums_prepped.dta is newer than the
* extract; set global IPUMS_FORCE 1 to rerun). Or on its own:  do code/10_ipums_flows.do
* Extract used Dec 8, 2026: cps_00001.dta, 8,772,397 rows, 2017m1-2019m12 + 2023m1-2026m10
* (2025m10 missing: shutdown). Comparison windows: 2017-19 averaged (36 months, seasonally
* balanced) vs the latest 12 months (2025m11-2026m10).
*
* Input: the IPUMS-CPS basic monthly extract (2017-01..2019-12 and 2023-01..latest),
*        cps_000NN.dta or cps_000NN.dta.gz in data/raw/ipums/. If several, the last one
*        alphabetically (= newest extract number) is used. Override with
*        global IPUMS_FILE "<full path to .dta>"   or   global IPUMS_DIR "<folder>".
* If no extract is found the file prints a message and exits without error.
*
* IPUMS codes used. All VERIFIED Dec 8, 2026 against the extract's value labels
* (label list EMPSTAT WKSTAT WNLOOK NILFACT ASECFLAG):
*   EMPSTAT  10 at work, 12 has job not at work            -> employed (E)
*            20/21/22 unemployed                           -> unemployed (U)
*            36 NILF retired                               -> N: retired
*            32 NILF unable to work                        -> N: unable to work (disabled)
*            30/31/33/34/35 NILF other (housework, school, other, unpaid <15h) -> N: other
*            01 armed forces, 00 NIU                       -> dropped
*   LABFORCE 1 no, 2 yes (not needed: EMPSTAT is finer)
*   NATIVITY 5 foreign born; 1-4 native born; 0 unknown (dropped from nativity splits)
*   MULTJOB  1 no, 2 yes (employed only)
*   UHRSWORKT usual hours, all jobs: 0-99 hours, 997 hours vary, 999 NIU
*   WKSTAT   verified: usually-full-time codes 10 11 12 13 21; used only when
*            UHRSWORKT = 997 (hours vary). Full-time = usual hours >= 35 otherwise.
*   WNLOOK   verified: discouraged reasons 1-5 = believes no work available, couldn't find
*            work, lacks schooling/training, employers think too young/old, other
*            discrimination (the BLS "discouraged worker" reasons). 999 = NIU.
*   LNKFW1MWT verified empirically: positive on 99.6% of records that link to t+1 and on
*            under 3% (0.01% in 2025-26) of records that only link back to t-1, so it sits
*            on the month-t record (LINKW_ON_NEXT 0). Falls back to WTFINL if missing/zero.
*   NILFACT  present in the monthly data for EMPSTAT 34 "nilf, other" only: 1 disabled,
*            2 ill, 3 in school, 4 taking care of house or family, 6 other, 99 blank. Used in
*            B to split "other" exits into caregiving / school / ill-disabled / other.
*   ASECFLAG only 2 (March basic) and missing; ASEC oversample rows (1) dropped as a guard.
*   IND      Census industry codes; employed range 170-9590, no zeros. 2017/2022 schemes
*            share the major-sector ranges below; unmapped employed codes are counted.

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
if "$IPUMS_DIR" == "" global IPUMS_DIR "$PROJ/data/raw/ipums"
if "$DISC_CODES" == "" global DISC_CODES "1 2 3 4 5"
if "$LINKW_ON_NEXT" == "" global LINKW_ON_NEXT 0

capture program list hl
if _rc {
    program define hl
        args section item value
        tempname fh
        file open `fh' using "$TAB/headline_results.csv", write append
        file write `fh' `"`section',`item',"' %12.4f (`value') _n
        file close `fh'
        di as result "`section' | `item' = " %9.3f (`value')
    end
}

* ---------------------------------------------------------------- find the extract
local f "$IPUMS_FILE"
if "`f'" == "" {
    capture mkdir "$IPUMS_DIR"
    local dtas : dir "$IPUMS_DIR" files "*.dta"
    if `"`dtas'"' == "" {
        local gzs : dir "$IPUMS_DIR" files "*.dta.gz"
        foreach z of local gzs {
            di as txt "Unzipping `z' ..."
            shell gunzip -k "$IPUMS_DIR/`z'"
        }
        local dtas : dir "$IPUMS_DIR" files "*.dta"
    }
    local dtas : list sort dtas
    local n : word count `dtas'
    if `n' == 0 {
        di as error "10_ipums_flows: no IPUMS extract found in $IPUMS_DIR"
        di as error "  (expected cps_000NN.dta or .dta.gz). Nothing run."
        exit
    }
    local last : word `n' of `dtas'
    local f "$IPUMS_DIR/`last'"
}
capture confirm file "`f'"
if _rc {
    di as error "10_ipums_flows: `f' not found. Nothing run."
    exit
}
di as result "10_ipums_flows: using `f'"

* ---------------------------------------------------------------- load only what we need
quietly describe using "`f'", varlist
local have `r(varlist)'
local haveL = lower("`have'")
local want year month cpsidp wtfinl lnkfw1mwt age sex nativity empstat wkstat uhrsworkt multjob wnlook ind nilfact asecflag
local need year month cpsidp wtfinl age empstat
foreach v of local need {
    local ok : list v in haveL
    if !`ok' {
        di as error "10_ipums_flows: required variable `v' missing from the extract. Nothing run."
        exit
    }
}
local use : list want & haveL
if "`have'" == "`haveL'" {
    use `use' using "`f'", clear
}
else {
    use "`f'", clear
    rename *, lower
    keep `use'
}
foreach v in lnkfw1mwt sex nativity wkstat uhrsworkt multjob wnlook ind nilfact asecflag {
    capture confirm variable `v'
    local has_`v' = (_rc == 0)
    if !`has_`v'' di as txt "  note: `v' not in extract; analyses that need it are skipped"
}

* ---------------------------------------------------------------- recode
if `has_asecflag' {
    drop if asecflag == 1
    drop asecflag
}
keep if age >= 16
gen int ym = ym(year, month)
format ym %tm

gen byte st = .
replace st = 1 if inlist(empstat, 10, 12)
replace st = 2 if inlist(empstat, 20, 21, 22)
replace st = 3 if empstat == 36
replace st = 4 if empstat == 32
replace st = 5 if inlist(empstat, 30, 31, 33, 34, 35)
label define st 1 "E" 2 "U" 3 "N: retired" 4 "N: unable to work" 5 "N: other", replace
label values st st
drop if missing(st)
gen byte emp = st == 1

gen byte agegrp = 1 + (age >= 25) + (age >= 35) + (age >= 45) + (age >= 55) + (age >= 65)
label define agegrp 1 "16-24" 2 "25-34" 3 "35-44" 4 "45-54" 5 "55-64" 6 "65+" 7 "25-54", replace
label values agegrp agegrp

gen byte sector = .
if `has_ind' {
    replace sector = 1  if inrange(ind, 170, 490)
    replace sector = 2  if inrange(ind, 570, 690)
    replace sector = 3  if ind == 770
    replace sector = 4  if inrange(ind, 1070, 3990)
    replace sector = 5  if inrange(ind, 4070, 4590)
    replace sector = 6  if inrange(ind, 4670, 5791)   // 5791 = 2022-scheme retail code
    replace sector = 7  if inrange(ind, 6070, 6390)
    replace sector = 8  if inrange(ind, 6470, 6781)   // 6781 = 2022-scheme information code
    replace sector = 9  if inrange(ind, 6870, 7190)
    replace sector = 10 if inrange(ind, 7270, 7790)
    replace sector = 11 if inrange(ind, 7860, 8470)
    replace sector = 12 if inrange(ind, 8560, 8690)
    replace sector = 13 if inrange(ind, 8770, 9290)
    replace sector = 14 if inrange(ind, 9370, 9590)
}
label define sector 1 "Ag & mining" 2 "Utilities" 3 "Construction" 4 "Manufacturing" ///
    5 "Wholesale" 6 "Retail" 7 "Transport & warehousing" 8 "Information" ///
    9 "Finance & real estate" 10 "Professional & business" 11 "Education & health" ///
    12 "Leisure & hospitality" 13 "Other services" 14 "Public administration", replace
label values sector sector
if `has_ind' {
    count if emp & missing(sector)
    di as txt "  employed with an unmapped IND code: " r(N)
}

* full-time (usual hours >= 35; WKSTAT only when hours vary)
gen byte ft = .
if `has_uhrsworkt' {
    replace ft = 0 if emp
    replace ft = 1 if emp & inrange(uhrsworkt, 35, 99)
    if `has_wkstat' replace ft = 1 if emp & uhrsworkt == 997 & inlist(wkstat, 10, 11, 12, 13, 21)
}
else if `has_wkstat' {
    replace ft = 0 if emp
    replace ft = 1 if emp & inlist(wkstat, 10, 11, 12, 13, 21)
}
gen byte ftemp = emp & ft == 1

gen byte fb = .
if `has_nativity' replace fb = (nativity == 5) if inrange(nativity, 1, 5)
gen byte mj = .
if `has_multjob' replace mj = (multjob == 2) if emp & inlist(multjob, 1, 2)

quietly summarize ym
local maxym = r(max)
local minym = r(min)
gen byte period = .
replace period = 1 if inrange(year, 2017, 2019)
replace period = 2 if ym > `maxym' - 12
label define period 1 "2017-19" 2 "Latest 12 months", replace
label values period period
di as txt "Data run `=string(`minym', "%tm")' to `=string(`maxym', "%tm")'; latest-12 window = " ///
    "`=string(`maxym'-11, "%tm")'-`=string(`maxym', "%tm")'"

* sanity check vs BLS: latest month, NSA, WTFINL (BLS uses composite weights, so expect
* differences of a tenth or two)
quietly {
    gen double _w = wtfinl
    summarize _w if ym == `maxym' & st == 1, meanonly
    local E = r(sum)
    summarize _w if ym == `maxym' & st == 2, meanonly
    local U = r(sum)
    summarize _w if ym == `maxym' & st == 1 & inrange(age, 25, 54), meanonly
    local Ep = r(sum)
    summarize _w if ym == `maxym' & inrange(age, 25, 54), meanonly
    local Pp = r(sum)
    drop _w
}
hl "10_sanity" "ur_nsa_latest_month" "(100 * `U' / (`E' + `U'))"
hl "10_sanity" "prime_epop_nsa_latest_month" "(100 * `Ep' / `Pp')"

compress
save "$CLEAN/ipums_prepped.dta", replace

* ================================================================ D. full-time prime-age EPOP
if !`has_uhrsworkt' & !`has_wkstat' di as txt "D skipped: no hours / WKSTAT"
else capture noisily {
    use "$CLEAN/ipums_prepped.dta", clear
    keep if inrange(age, 25, 54)
    collapse (mean) epop = emp ft_epop = ftemp [pw = wtfinl], by(ym)
    replace epop = 100 * epop
    replace ft_epop = 100 * ft_epop
    gen pt_gap = epop - ft_epop
    rename ym date
    tsset date
    tsfill
    export delimited using "$TAB/10d_ft_epop_monthly.csv", replace
    foreach p in 1 2 {
        if `p' == 1 local cond "inrange(year(dofm(date)), 2017, 2019)"
        if `p' == 2 local cond "date > `maxym' - 12"
        foreach v in epop ft_epop {
            quietly summarize `v' if `cond', meanonly
            if r(N) hl "10d" "`v'_p`p'" r(mean)
        }
    }
    twoway (line epop date, cmissing(n) lcolor(navy)) ///
           (line ft_epop date, cmissing(n) lcolor(cranberry) yaxis(2)), ///
        title("Prime-age employment rate: all jobs vs full-time only") ///
        ytitle("Employed, % of 25-54 (left)") ytitle("Employed full-time, % of 25-54 (right)", axis(2)) ///
        ylabel(, angle(horizontal)) ylabel(, angle(horizontal) axis(2)) xtitle("") ///
        legend(order(1 "All employed (Wolfers' line)" 2 "Usually full-time") rows(1)) ///
        note("Source: IPUMS-CPS basic monthly, WTFINL. Full-time = usual hours 35+ (all jobs)." ///
             "Gap 2020-2022 = not in extract.") name(main, replace)
    savefig 10d_ft_epop, caption("Prime-age EPOP vs full-time-only EPOP, IPUMS") tags(ipums) star
}

* ================================================================ E. multiple jobholding
if !`has_multjob' di as txt "E skipped: no MULTJOB"
else capture noisily {
    use "$CLEAN/ipums_prepped.dta", clear
    keep if !missing(mj) & !missing(period)
    tempfile e0 e1
    save `e0'
    collapse (mean) mj [pw = wtfinl], by(period agegrp)
    gen str12 dim = "age"
    decode agegrp, gen(group)
    drop agegrp
    save `e1'
    use `e0', clear
    keep if !missing(fb)
    collapse (mean) mj [pw = wtfinl], by(period fb)
    gen str12 dim = "nativity"
    gen str20 group = cond(fb == 1, "Foreign born", "Native born")
    drop fb
    append using `e1'
    replace mj = 100 * mj
    order dim group period mj
    sort dim group period
    export delimited using "$TAB/10e_multjob.csv", replace
    graph hbar (asis) mj, over(period) over(group) asyvars ///
        title("Multiple jobholding rate, % of employed") ytitle("%") ///
        bar(1, color(gs10)) bar(2, color(navy)) ///
        note("Source: IPUMS-CPS basic monthly, WTFINL. MULTJOB = 2.") name(main, replace)
    savefig 10e_multjob, caption("Multiple jobholding by age and nativity, 2017-19 vs latest 12m") tags(ipums) star
}

* ================================================================ F. nativity weighting check
if !`has_nativity' di as txt "F skipped: no NATIVITY"
else capture noisily {
    use "$CLEAN/ipums_prepped.dta", clear
    keep if inrange(age, 25, 54) & !missing(fb)
    gen double w = wtfinl
    gen double we = wtfinl * emp
    collapse (sum) w we, by(ym fb)
    reshape wide w we, i(ym) j(fb)
    gen fbshare  = 100 * w1 / (w0 + w1)
    gen epop     = 100 * (we0 + we1) / (w0 + w1)
    gen epop_nat = 100 * we0 / w0
    gen epop_fb  = 100 * we1 / w1
    quietly summarize fbshare if year(dofm(ym)) == 2023, meanonly
    local s23 = r(mean)
    local basenote "2023 average"
    if r(N) == 0 {
        quietly summarize fbshare if ym == `minym', meanonly
        local s23 = r(mean)
        local basenote "first month (no 2023 data)"
    }
    gen epop_rw = (`s23' / 100) * epop_fb + (1 - `s23' / 100) * epop_nat
    gen rw_gap = epop_rw - epop
    rename ym date
    tsset date
    tsfill
    export delimited using "$TAB/10f_nativity_epop.csv", replace
    hl "10f" "fbshare_base" `s23'
    quietly summarize rw_gap if date > `maxym' - 12, meanonly
    if r(N) hl "10f" "epop_rw_minus_actual_latest12" r(mean)
    quietly summarize fbshare if date > `maxym' - 12, meanonly
    if r(N) hl "10f" "fbshare_latest12" r(mean)
    twoway (line epop date, cmissing(n) lcolor(navy)) ///
           (line epop_rw date, cmissing(n) lcolor(cranberry) lpattern(dash)) ///
           (line fbshare date, cmissing(n) lcolor(gs10) yaxis(2)), ///
        title("Is weighting to immigrant totals propping up prime-age EPOP?") ///
        ytitle("Employed, % of 25-54") ytitle("Foreign-born share of 25-54, %", axis(2)) ///
        ylabel(, angle(horizontal)) ylabel(, angle(horizontal) axis(2)) xtitle("") ///
        legend(order(1 "Actual" 2 "Foreign-born share held at `basenote'" 3 "Foreign-born share (right)") rows(2)) ///
        note("Source: IPUMS-CPS basic monthly, WTFINL. Reweighted EPOP = fixed-share mix of native and" ///
             "foreign-born EPOP. NATIVITY 5 = foreign born. Gap 2020-2022 = not in extract.") name(main, replace)
    savefig 10f_nativity_epop, caption("Prime-age EPOP actual vs nativity-share held fixed") tags(ipums) star
}

* ================================================================ link month t to t+1
* CPSIDP is the IPUMS person identifier across months (it follows the 4-8-4 rotation).
* A pair is kept only if the person is seen in consecutive months with the same sex and an
* age change of 0 or 1 (or both 80+, the top code).
use "$CLEAN/ipums_prepped.dta", clear
keep cpsidp ym year age sex st agegrp sector fb wtfinl period ///
    `=cond(`has_lnkfw1mwt', "lnkfw1mwt", "")' `=cond(`has_wnlook', "wnlook", "")' `=cond(`has_nilfact', "nilfact", "")' `=cond(`has_multjob', "mj", "")'
drop if missing(cpsidp) | cpsidp == 0
duplicates drop cpsidp ym, force
sort cpsidp ym
by cpsidp: gen byte lk = _n < _N & ym[_n + 1] == ym + 1
capture confirm variable sex
if !_rc by cpsidp: replace lk = 0 if lk & sex[_n + 1] != sex
by cpsidp: replace lk = 0 if lk & !(inrange(age[_n + 1] - age, 0, 1) | (age >= 80 & age[_n + 1] >= 80))
by cpsidp: gen byte st1 = st[_n + 1] if lk
by cpsidp: gen byte sector1 = sector[_n + 1] if lk
label values st1 st
label values sector1 sector
if `has_wnlook' by cpsidp: gen int wnlook1 = wnlook[_n + 1] if lk
if `has_nilfact' by cpsidp: gen int nilfact1 = nilfact[_n + 1] if lk
if `has_multjob' by cpsidp: gen byte mj1 = mj[_n + 1] if lk
gen double w = .
if `has_lnkfw1mwt' {
    if $LINKW_ON_NEXT by cpsidp: replace w = lnkfw1mwt[_n + 1] if lk
    else replace w = lnkfw1mwt if lk
}
count if lk & (missing(w) | w <= 0)
di as txt "  pairs falling back to WTFINL (no positive LNKFW1MWT): " r(N)
replace w = wtfinl if lk & (missing(w) | w <= 0)
keep if lk
count
di as result "  linked person-month pairs: " r(N)
tempfile linked
save `linked'

* ================================================================ A. gross flows by age
capture noisily {
    use `linked', clear
    keep if !missing(period)
    bysort period ym: gen byte firstm = _n == 1
    bysort period: egen nmon = total(firstm)
    expand 2 if inrange(agegrp, 2, 4), gen(dup)
    replace agegrp = 7 if dup
    drop if agegrp == 1
    tempfile a
    save `a'
    * detailed: from -> to (N split three ways)
    collapse (sum) flow = w (first) nmon, by(period agegrp st st1)
    bysort period agegrp st: egen from_tot = total(flow)
    gen rate = 100 * flow / from_tot
    replace flow = flow / nmon / 1000
    label variable flow "Monthly average flow (thousands)"
    label variable rate "% of the 'from' state moving in a month"
    decode st, gen(from)
    decode st1, gen(to)
    decode agegrp, gen(band)
    decode period, gen(window)
    keep window band from to flow rate
    order window band from to flow rate
    export delimited using "$TAB/10a_flows_long.csv", replace
    * summary: the transitions that matter, with N combined for U->N
    use `a', clear
    gen byte st1g = cond(st1 >= 3, 3, st1)
    gen str20 trans = ""
    replace trans = "U to E" if st == 2 & st1g == 1
    replace trans = "U to N (any)" if st == 2 & st1g == 3
    replace trans = "E to N: retired" if st == 1 & st1 == 3
    replace trans = "E to N: unable" if st == 1 & st1 == 4
    replace trans = "E to N: other" if st == 1 & st1 == 5
    replace trans = "E to U" if st == 1 & st1 == 2
    bysort period agegrp st: egen double from_tot = total(w)
    keep if trans != ""
    collapse (sum) flow = w (first) from_tot nmon, by(period agegrp trans)
    gen rate = 100 * flow / from_tot
    keep period agegrp trans rate
    reshape wide rate, i(agegrp trans) j(period)
    capture confirm variable rate1
    if _rc gen rate1 = .
    capture confirm variable rate2
    if _rc gen rate2 = .
    rename rate1 rate_2017_19
    rename rate2 rate_latest12
    gen diff = rate_latest12 - rate_2017_19
    decode agegrp, gen(band)
    order band trans rate_2017_19 rate_latest12 diff
    sort agegrp trans
    export delimited band trans rate_2017_19 rate_latest12 diff using "$TAB/10a_flows_summary.csv", replace
    foreach b in 4 7 {
        foreach t in "U to E" "U to N (any)" {
            local tt = subinstr(subinstr(subinstr("`t'", " ", "", .), "(", "", .), ")", "", .)
            quietly summarize rate_latest12 if agegrp == `b' & trans == "`t'", meanonly
            if r(N) hl "10a" "`tt'_age`b'_latest12" r(mean)
            quietly summarize rate_2017_19 if agegrp == `b' & trans == "`t'", meanonly
            if r(N) hl "10a" "`tt'_age`b'_2017_19" r(mean)
        }
    }
    keep if inlist(trans, "U to E", "U to N (any)")
    graph hbar rate_2017_19 rate_latest12, over(trans) over(agegrp) ///
        title("Where do the unemployed go each month?") ///
        ytitle("% of unemployed moving in a month") ///
        bar(1, color(gs10)) bar(2, color(navy)) ///
        legend(order(1 "2017-19" 2 "Latest 12 months") rows(1)) ///
        note("Source: IPUMS-CPS basic monthly, persons linked month to month by CPSIDP," ///
             "weighted by LNKFW1MWT (WTFINL if missing).") name(main, replace)
    savefig 10a_unemployed_exits, caption("U to E vs U to N rates by age, 2017-19 vs latest 12m (IPUMS)") tags(ipums) star
}

* ================================================================ B. why people leave the labor force
capture noisily {
    use `linked', clear
    keep if !missing(period) & inlist(st, 1, 2) & inrange(st1, 3, 5)
    gen byte exitc = st1
    * "other" exits split: discouraged (WNLOOK) first, then NILFACT major activity
    if `has_nilfact' {
        replace exitc = 7 if st1 == 5 & nilfact1 == 4
        replace exitc = 8 if st1 == 5 & nilfact1 == 3
        replace exitc = 9 if st1 == 5 & inlist(nilfact1, 1, 2)
    }
    if `has_wnlook' {
        gen byte disc = 0
        foreach c of global DISC_CODES {
            replace disc = 1 if wnlook1 == `c'
        }
        replace exitc = 6 if st1 == 5 & disc
    }
    label define exitc 3 "Retired" 4 "Unable to work" 5 "Other" 6 "Discouraged" ///
        7 "Caregiving" 8 "In school" 9 "Ill or disabled (other)", replace
    label values exitc exitc
    gen byte band = .
    tempfile b
    save `b'
    clear
    tempfile ball
    local first 1
    foreach bb in 45-54 25-54 55-64 {
        use `b', clear
        if "`bb'" == "45-54" keep if agegrp == 4
        if "`bb'" == "25-54" keep if inrange(agegrp, 2, 4)
        if "`bb'" == "55-64" keep if agegrp == 5
        if _N == 0 continue
        collapse (sum) w, by(period st exitc)
        bysort period st: egen tot = total(w)
        gen share = 100 * w / tot
        gen str6 band = "`bb'"
        if !`first' append using `ball'
        save `ball', replace
        local first 0
    }
    if `first' di as txt "B: no exits to N in the linked data"
    else {
    use `ball', clear
    decode st, gen(from)
    decode exitc, gen(reason)
    decode period, gen(window)
    keep band window from reason share
    order band from window reason share
    sort band from window reason
    export delimited using "$TAB/10b_exit_reasons.csv", replace
    foreach r in "Retired" "Unable to work" "Discouraged" "Caregiving" "Other" {
        local rr = subinstr("`r'", " ", "_", .)
        quietly summarize share if band == "45-54" & from == "U" & reason == "`r'" & window == "Latest 12 months", meanonly
        if r(N) hl "10b" "U_exit_`rr'_4554_latest12" r(mean)
    }
    * reload the exported table for the chart
    import delimited using "$TAB/10b_exit_reasons.csv", clear
    keep if band == "45-54"
    encode reason, gen(rsn)
    encode window, gen(win)
    encode from, gen(frm)
    graph hbar (asis) share, over(rsn) over(win) over(frm) asyvars stack ///
        title("Ages 45-54: why people leave the labor force") ///
        ytitle("% of exits to not-in-labor-force") ///
        note("Source: IPUMS-CPS basic monthly, linked t to t+1. Reason from EMPSTAT at t+1." ///
             "Other-NILF split: discouraged (WNLOOK 1-5) first, then NILFACT (caregiving," ///
             "school, ill/disabled). 2017-19 averaged vs 2025m11-2026m10.") name(main, replace)
    savefig 10b_exit_reasons_4554, caption("Ages 45-54: E->N and U->N exits by reason, 2017-19 vs latest 12m") tags(ipums) star
    }
}

* ================================================================ C. refill share (theta) proxy
* Question: when people 55+ retire out of a sector, does that sector hire more under-55s?
* R = 55+ employed at t who are NILF-retired at t+1, by their sector at t (jobs vacated).
* H = under-55s not employed at t who are employed at t+1, by sector at t+1 (hires).
* Regress H on R across sector-months with sector and month fixed effects.
* theta ~ hires per retirement. CAVEATS: correlational only; 14 coarse sectors; hires have
* many causes (demand shocks hit both); job-to-job moves and payroll hires are not seen;
* small cells are noisy. Treat theta as a rough bound for 08's prior, not a causal estimate.
if !`has_ind' di as txt "C skipped: no IND"
else capture noisily {
    use `linked', clear
    tempfile R H
    preserve
    keep if st == 1 & st1 == 3 & age >= 55 & !missing(sector)
    collapse (sum) R = w, by(sector ym)
    save `R'
    restore
    keep if st != 1 & st1 == 1 & age < 55 & !missing(sector1)
    rename sector1 hsector
    drop sector
    rename hsector sector
    collapse (sum) H = w, by(sector ym)
    merge 1:1 sector ym using `R', nogenerate
    fillin sector ym
    replace R = 0 if missing(R)
    replace H = 0 if missing(H)
    replace R = R / 1000
    replace H = H / 1000
    gen byte period = .
    replace period = 1 if inrange(year(dofm(ym)), 2017, 2019)
    replace period = 2 if ym > `maxym' - 12
    tempname ph
    tempfile th
    postfile `ph' str16 sample double(theta se lb ub ratio_H_R) long n using `th'
    foreach s in all 2017_19 latest12 {
        local cond "1"
        if "`s'" == "2017_19" local cond "period == 1"
        if "`s'" == "latest12" local cond "period == 2"
        capture regress H R i.sector i.ym if `cond', vce(robust)
        if _rc {
            di as txt "C: regression failed for `s' (rc=`=_rc')"
            continue
        }
        local b = _b[R]
        local se = _se[R]
        local nn = e(N)
        quietly summarize H if `cond', meanonly
        local hs = r(sum)
        quietly summarize R if `cond', meanonly
        local rs = r(sum)
        post `ph' ("`s'") (`b') (`se') (`b' - invttail(e(df_r), .025) * `se') ///
            (`b' + invttail(e(df_r), .025) * `se') (cond(`rs' > 0, `hs' / `rs', .)) (`nn')
        hl "10c" "theta_`s'" `b'
        hl "10c" "theta_se_`s'" `se'
    }
    postclose `ph'
    preserve
    use `th', clear
    list, noobs abbrev(12)
    export delimited using "$TAB/10c_theta.csv", replace
    restore
    * FWL scatter: hires vs retirements after removing sector and month effects
    capture {
        regress H i.sector i.ym
        predict double H_r, resid
        regress R i.sector i.ym
        predict double R_r, resid
        twoway (scatter H_r R_r, msize(small) mcolor(navy%40)) (lfit H_r R_r, lcolor(cranberry)), ///
            title("Do retirements in a sector come with more hires of under-55s?") ///
            xtitle("55+ retirements, thousands (sector and month effects removed)") ///
            ytitle("Under-55 hires, thousands (same)") ylabel(, angle(horizontal)) legend(off) ///
            note("Source: IPUMS-CPS linked t to t+1, 14 sectors. Slope = rough refill share (theta)." ///
                 "Correlational: common demand shocks move both. See 10c_theta.csv.") name(main, replace)
        savefig 10c_theta_scatter, caption("Refill-share proxy: under-55 hires vs 55+ retirements by sector-month") tags(ipums) star
    }
}

* ================================================================ G. multiple-job "unwinding"
* Hypothesis: moonlighters dropped second jobs and unemployed people were hired into them,
* lowering U-3 through ordinary job-finding. This channel sits INSIDE the 08 "hiring/demand"
* row, not on top of it.
* 1. Among people employed in t and t+1 (linked, LNKFW1MWT): second jobs shed = MULTJOB 2->1,
*    added = 1->2, net shed = shed - added. Monthly averages, annualized (x12). Compared with
*    the published BLS change in multiple jobholders (SA, Nov25->Nov26: -439k).
* 2. Sector-month regression of U->E plus N->E hires (sector at t+1) on net second jobs shed
*    (sector of the primary job at t), sector and month FE, robust SE. Correlational.
* 3. Upper bound: if every net shed second job went to an unemployed person,
*    dU-3 = -(net shed)/LF. Net shed is taken from the LEVEL change in multiple jobholders
*    (BLS published -439k; IPUMS cross-section as a check), because the month-to-month
*    MULTJOB flows are dominated by reporting noise: gross 2->1 and 1->2 switches run about
*    20M+/yr each and their net (7-8M/yr, in 2018 too) is far larger than the ~8.5M stock
*    or any level change, so answers flip between interviews. The flows are reported but
*    not used for the bound. Implied = upper bound x the hires-per-shed-job coefficient.
if !`has_multjob' | !`has_ind' di as txt "G skipped: needs MULTJOB and IND"
else capture noisily {
    use `linked', clear
    gen byte g_win = .
    replace g_win = 1 if year(dofm(ym)) == 2018
    replace g_win = 2 if ym > `maxym' - 12 & ym < `maxym'
    label define g_win 1 "2018" 2 "Latest 12 months", replace
    label values g_win g_win
    gen byte shed = st == 1 & st1 == 1 & mj == 1 & mj1 == 0
    gen byte addj = st == 1 & st1 == 1 & mj == 0 & mj1 == 1
    gen byte hire = inlist(st, 2, 3, 4, 5) & st1 == 1
    gen double w_shed = w * shed
    gen double w_add  = w * addj
    gen double w_hire = w * hire
    gen double w_lf   = w * inlist(st, 1, 2)
    tempfile g0
    save `g0'

    * 1. national monthly net shed
    collapse (sum) shed = w_shed add = w_add lf = w_lf, by(ym g_win)
    gen net = (shed - add) / 1000
    replace shed = shed / 1000
    replace add = add / 1000
    tempfile gm
    save `gm'
    tempname gp
    tempfile gt
    postfile `gp' str24 item double value str60 note using `gt'
    foreach k in 1 2 {
        quietly count if g_win == `k'
        local nm = r(N)
        foreach v in shed add net {
            quietly summarize `v' if g_win == `k', meanonly
            local m_`v'_`k' = r(mean)
            local a_`v'_`k' = 12 * r(mean)
        }
        quietly summarize lf if g_win == `k', meanonly
        local lf_`k' = r(mean) / 1000
        local lab = cond(`k' == 1, "2018", "latest12")
        post `gp' ("annual_shed_`lab'") (`a_shed_`k'') ("thousands, 12 x monthly mean over `nm' pair-months")
        post `gp' ("annual_added_`lab'") (`a_add_`k'') ("thousands")
        post `gp' ("annual_net_shed_`lab'") (`a_net_`k'') ("thousands; positive = net second jobs shed")
        hl "10g" "annual_net_shed_`lab'" `a_net_`k''
    }
    * cross-section level change of multiple jobholders, first vs last month of the window
    use "$CLEAN/ipums_prepped.dta", clear
    keep if mj == 1 & inlist(ym, `maxym' - 11, `maxym')
    collapse (sum) wtfinl, by(ym)
    quietly summarize wtfinl if ym == `maxym', meanonly
    local lv1 = r(mean)
    quietly summarize wtfinl if ym == `maxym' - 11, meanonly
    local lv0 = r(mean)
    local dlev = (`lv1' - `lv0') / 1000
    * labor force for the bound: cross-section WTFINL, latest-12 average (linked weights do not
    * sum to the full labor force)
    use "$CLEAN/ipums_prepped.dta", clear
    keep if ym > `maxym' - 12 & inlist(st, 1, 2)
    collapse (sum) wtfinl, by(ym)
    quietly summarize wtfinl, meanonly
    local lfx = r(mean) / 1000
    post `gp' ("labor_force_latest12") (`lfx') ("thousands, NSA, WTFINL, cross-section average")
    post `gp' ("level_change_ipums") (`dlev') ("thousands, NSA, `=string(`maxym'-11,"%tm")' to `=string(`maxym',"%tm")', WTFINL")
    post `gp' ("level_change_bls_published") (-439) ("thousands, SA, Nov25-Nov26 (5.7% to 5.4%)")
    hl "10g" "level_change_ipums" `dlev'

    * 2. sector-month regression
    use `g0', clear
    keep if !missing(sector) | !missing(sector1)
    preserve
    keep if (shed | addj) & !missing(sector)
    gen double netw = w_shed - w_add
    collapse (sum) X = netw, by(sector ym)
    tempfile gx
    save `gx'
    restore
    keep if hire & !missing(sector1)
    drop sector
    rename sector1 sector
    collapse (sum) H = w_hire, by(sector ym)
    merge 1:1 sector ym using `gx', nogenerate
    fillin sector ym
    replace X = 0 if missing(X)
    replace H = 0 if missing(H)
    replace X = X / 1000
    replace H = H / 1000
    capture regress H X i.sector i.ym, vce(robust)
    if !_rc {
        local gb = _b[X]
        local gse = _se[X]
        local glb = `gb' - invttail(e(df_r), .025) * `gse'
        local gub = `gb' + invttail(e(df_r), .025) * `gse'
        post `gp' ("hires_per_shed_job") (`gb') ("sector-month FE regression, all months, N=`e(N)'")
        post `gp' ("hires_per_shed_job_lb") (`glb') ("95% CI")
        post `gp' ("hires_per_shed_job_ub") (`gub') ("95% CI")
        hl "10g" "hires_per_shed_job" `gb'
        hl "10g" "hires_per_shed_job_se" `gse'
    }
    else local gb = .

    * 3. pp bounds for the latest 12 months
    local ub_pp = -100 * 439 / `lfx'
    local ub_pp_ipums = 100 * `dlev' / `lfx'
    post `gp' ("dUR_upper_bound_pp_ipums") (`ub_pp_ipums') ("same, using the IPUMS level change")
    post `gp' ("flow_net_shed_excess_vs_2018") (`a_net_2' - `a_net_1') ("thousands/yr; NOISY, not used for the bound")
    local imp_pp = `ub_pp' * `gb'
    local imp_lb = `ub_pp' * `glb'
    local imp_ub = `ub_pp' * `gub'
    post `gp' ("dUR_upper_bound_pp") (`ub_pp') ("every net shed second job (BLS -439k) hired an unemployed person")
    post `gp' ("dUR_implied_pp") (`imp_pp') ("upper bound x hires-per-shed-job coefficient")
    post `gp' ("dUR_implied_pp_lb") (`imp_lb') ("95% CI end")
    post `gp' ("dUR_implied_pp_ub") (`imp_ub') ("95% CI end")
    hl "10g" "dUR_upper_bound_pp" `ub_pp'
    hl "10g" "dUR_implied_pp" `imp_pp'
    postclose `gp'
    preserve
    use `gt', clear
    format value %10.3f
    list, noobs abbrev(24)
    export delimited using "$TAB/10g_multjob_unwinding.csv", replace
    restore

    * chart: annualized second jobs shed / added / net, 2018 vs latest 12 months
    clear
    set obs 6
    gen byte win = 1 + (_n > 3)
    gen byte kind = mod(_n - 1, 3) + 1
    gen double v = .
    foreach k in 1 2 {
        replace v = `a_shed_`k'' if win == `k' & kind == 1
        replace v = `a_add_`k''  if win == `k' & kind == 2
        replace v = `a_net_`k''  if win == `k' & kind == 3
    }
    label define kind 1 "Second jobs shed" 2 "Second jobs added" 3 "Net shed", replace
    label define win 1 "2018" 2 "Latest 12 months", replace
    label values kind kind
    label values win win
    graph hbar (asis) v, over(win) over(kind) asyvars ///
        bar(1, color(gs10)) bar(2, color(navy)) blabel(bar, format(%9.0fc)) ///
        title("Did dropped second jobs open work for the unemployed?", size(medium)) ///
        yscale(range(0 31000)) ylabel(0(5000)30000, format(%9.0fc)) ///
        graphregion(margin(l+6 r+6)) xsize(7.5) ysize(5.5) ///
        ytitle("Thousands per year (annualized monthly flows)") ///
        note("Source: IPUMS-CPS basic monthly, people employed in both months, linked t to t+1, LNKFW1MWT." ///
             "Shed = MULTJOB 2 to 1, added = 1 to 2. Gross switches dwarf the actual level change (BLS -439k," ///
             "IPUMS `=string(`dlev', "%5.0f")'k), so most switching is reporting noise. Upper bound on dU-3 if all 439k" ///
             "went to unemployed people: `=string(`ub_pp', "%5.2f")' pp; implied by the sector regression: `=string(`imp_pp', "%5.2f")' pp" ///
             "(95% CI `=string(`imp_ub', "%5.2f")' to `=string(`imp_lb', "%5.2f")'). Part of the 08 hiring/demand row, not added to it.", size(vsmall)) name(main, replace)
    savefig 10g_multjob_unwinding, caption("Multiple-job unwinding: second jobs shed vs added, 2018 vs latest 12m (IPUMS)") tags(ipums) star
}

di as result "10_ipums_flows done. Tables 10a-10g in $TAB."
