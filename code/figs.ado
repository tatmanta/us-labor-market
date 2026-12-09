*! figs 1.0  --  list FIGURES.md rows (all, or those matching a word):  figs   |  figs older
*===============================================================================================
* File:      figs.ado
* Purpose:   List FIGURES.md rows, all or those matching a word (figs older).
* Inputs:    output/figures/FIGURES.md
* Outputs:   Results window only
* Supports:  Finding figures while working
*            Post: Substack, Dec 9, 2026 ("Spent a Tuesday Night Trying to Prove Justin Wolfers Wrong")
* Author:    Travis A. Tatman
* Date:      Dec 8, 2026
*===============================================================================================
program define figs
    version 17
    args term
    local root "$PROJ"
    if "`root'" == "" local root "`c(pwd)'"
    if "`term'" == "" {
        type "`root'/output/figures/FIGURES.md"
        exit
    }
    tempname fh
    file open `fh' using "`root'/output/figures/FIGURES.md", read text
    file read `fh' line
    while r(eof) == 0 {
        if strpos(lower(`"`macval(line)'"'), lower("`term'")) di `"`macval(line)'"'
        file read `fh' line
    }
    file close `fh'
end
