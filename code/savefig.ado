*! savefig 1.0  --  save the graph on screen + log it so you can find it later
*===============================================================================================
* File:      savefig.ado
* Purpose:   Export the graph on screen as PNG + .gph and log a row in output/figures/FIGURES.md.
* Inputs:    The current Stata graph
* Outputs:   output/figures/<name>.png, output/figures/gph/<name>.gph, FIGURES.md row
* Supports:  Every figure saved by steps 06-14
*            Post: Substack, Dec 9, 2026 ("Spent a Tuesday Night Trying to Prove Justin Wolfers Wrong")
* Author:    Travis A. Tatman
* Date:      Dec 9, 2026
*===============================================================================================
*  Usage (right after any graph is drawn, in a do-file or the Command window):
*     savefig ur_by_age, caption("U-3 change by age group, Nov25-Nov26") tags(older ur) star
*  Writes:
*     output/figures/<name>.png          (for docs/slides; subdir(post) -> output/figures/post/<name>.png)
*     width(#) sets the export width in px (default 1600)
*     output/figures/gph/<name>.gph      (editable: reopen with  graph use output/figures/gph/<name>.gph)
*     output/figures/FIGURES.md          (one row per save: date, star, name, caption, tags, source, data vintage)
*  Recall:  open FIGURES.md, search a tag, or in Stata:  figs older   (lists rows matching "older")
program define savefig
    version 17
    syntax anything(name=fname id="figure name"), [CAPtion(string) TAGs(string) STAR GRaph(string) SUBdir(string) Width(integer 1600)]
    local root "$PROJ"
    if "`root'" == "" local root "`c(pwd)'"
    local fdir "`root'/output/figures"
    capture mkdir "`fdir'/gph"
    * optional subdir(): PNG goes to output/figures/<subdir>/, branded copy to <subdir>/branded/
    local pdir "`fdir'"
    local rel "`fname'.png"
    local bout ""
    if "`subdir'" != "" {
        local pdir "`fdir'/`subdir'"
        capture mkdir "`pdir'"
        local rel "`subdir'/`fname'.png"
        local bout `"--out "`pdir'/branded""'
    }
    local g = cond("`graph'" == "", "", "name(`graph')")
    quietly graph export "`pdir'/`fname'.png", replace width(`width') `g'
    quietly graph save `graph' "`fdir'/gph/`fname'.gph", replace
    * stamp credit + logo on a copy in output/figures/branded/ (needs ~/.venvs/unemp2026 with Pillow)
    local py : env HOME
    capture confirm file "`py'/.venvs/unemp2026/bin/python"
    if !_rc quietly shell "`py'/.venvs/unemp2026/bin/python" "`root'/code/brand_fig.py" "`pdir'/`fname'.png" `bout'
    local src = cond("$CURRENT_DO" == "", "interactive", "$CURRENT_DO")
    local vintage "n/a"
    capture confirm variable date
    if !_rc {
        quietly summarize date, meanonly
        local vintage = "thru " + string(r(max), "%tm")
    }
    local stamp = "`c(current_date)' `c(current_time)'"
    local s = cond("`star'" != "", "*", "")
    capture confirm file "`fdir'/FIGURES.md"
    if _rc {
        file open fh2 using "`fdir'/FIGURES.md", write text
        file write fh2 "# Figure index" _n _n "Reopen editable: graph use output/figures/gph/NAME.gph" _n _n
        file write fh2 "| saved | star | name | caption | tags | source | data thru |" _n "|---|---|---|---|---|---|---|" _n
        file close fh2
    }
    * rewrite the index without any earlier row for this figure, then append the new row
    tempfile tmpidx
    tempname fin fout
    file open `fin' using "`fdir'/FIGURES.md", read text
    file open `fout' using `tmpidx', write text replace
    file read `fin' line
    while r(eof) == 0 {
        if strpos(`"`macval(line)'"', "[`fname'](`rel')") == 0 file write `fout' `"`macval(line)'"' _n
        file read `fin' line
    }
    file close `fin'
    file write `fout' "| `stamp' | `s' | [`fname'](`rel') | `caption' | `tags' | `src' | `vintage' |" _n
    file close `fout'
    copy `tmpidx' "`fdir'/FIGURES.md", replace
    di as txt "saved -> `pdir'/`fname'.png  (+ .gph, logged in FIGURES.md)"
end
