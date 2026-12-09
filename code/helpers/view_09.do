*===============================================================================================
* File:      view_09.do
* Purpose:   Show the job-quality comparison from step 09.
* Inputs:    output/tables/09_*.csv, output/figures/gph/09_*.gph
* Outputs:   Results window and graphs only
* Supports:  Interactive helper (not run by 00_master.do)
* Author:    Travis A. Tatman
* Date:      Dec 8, 2026
*===============================================================================================
* Run from the project root:  do code/helpers/view_09.do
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

* Months with U-3 in [3.8, 4.2]: 2017-19 vs 2024-26, and the latest month ("now")
import delimited using "output/tables/09_two_4pct_hidden_slack.csv", clear
format mean_2017_19 mean_2024_26 diff now %9.2f
list measure mean_2017_19 mean_2024_26 diff now, noobs sep(0) abbrev(14)

* Monthly series since 2017 (open in the Data Browser)
import delimited using "output/tables/09_hidden_slack_monthly.csv", clear
graph use "output/figures/gph/09_job_quality.gph", name(main, replace)
