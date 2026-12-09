*===============================================================================================
* File:      view_10.do
* Purpose:   Show the IPUMS microdata results from step 10.
* Inputs:    output/tables/10*.csv, output/figures/gph/10_*.gph
* Outputs:   Results window and graphs only
* Supports:  Interactive helper (not run by 00_master.do)
* Author:    Travis A. Tatman
* Date:      Dec 9, 2026
*===============================================================================================
* Run from the project root:  do code/helpers/view_10.do
* Find the project root (works from the root, code/ or code/helpers/)
capture confirm file "code/series.csv"
if _rc capture cd ".."
capture confirm file "code/series.csv"
if _rc capture cd ".."
capture confirm file "code/series.csv"
if _rc {
    di as error "Run this from the project root (the folder that holds code/)."
    exit 601
}

capture confirm file "output/tables/10a_flows_summary.csv"
if _rc {
    di as error "No IPUMS results yet. Put the extract in data/raw/ipums/ and run  do code/10_ipums_flows.do"
    exit
}

* A. Monthly transition rates (% of the 'from' state), 2017-19 vs latest 12 months
import delimited using "output/tables/10a_flows_summary.csv", clear
format rate_2017_19 rate_latest12 diff %8.2f
list band trans rate_2017_19 rate_latest12 diff, noobs sepby(band) abbrev(14)

* B. Why people leave the labor force (% of exits to NILF)
import delimited using "output/tables/10b_exit_reasons.csv", clear
format share %8.1f
list band from window reason share, noobs sepby(band from window) abbrev(14)

* C. Refill-share proxy (theta): under-55 hires per 55+ retirement, sector-month FE regression
import delimited using "output/tables/10c_theta.csv", clear
format theta se lb ub ratio_h_r %8.3f
list, noobs abbrev(12)

* G. Multiple-job unwinding: second jobs shed vs added, and the pp bound on U-3
capture confirm file "output/tables/10g_multjob_unwinding.csv"
if !_rc {
    import delimited using "output/tables/10g_multjob_unwinding.csv", clear
    format value %12.3f
    list item value note, noobs abbrev(24)
}

capture graph use "output/figures/gph/10b_exit_reasons_4554.gph", name(main, replace)
