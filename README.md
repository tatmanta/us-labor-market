# US labor market analyses

Code, data and results behind my posts on the US job market. Each analysis checks a public claim against BLS, Census, DOL and IPUMS-CPS data, and every published number can be traced to a table in this repo.

![Employers are making about 830,000 fewer hires a month than they normally would at today's unemployment rate](output/figures/r_post/tatman_05_hiring-gap_r.png)

*Hiring has fallen below what a 4% unemployment rate would normally bring: about 830,000 fewer hires a month (Oct 2026) than the 2001-19 relationship between hires and unemployment predicts. Source: BLS JOLTS and CPS.*

## Analyses

| Date | Question | Folder | Published post |
|---|---|---|---|
| Dec 9, 2026 | Did unemployment fall to 4% because people gave up, or because of aging and slower immigration, as Justin Wolfers argued? | [analyses/2026-12-wolfers-check](analyses/2026-12-wolfers-check/) | [Spent a Tuesday Night Trying to Prove Justin Wolfers Wrong About Unemployment. Update: I Could Not.](https://travisandrewtatman.substack.com/p/wolfers-unemployment-4-percent) |

Each analysis folder has its own README with the findings, the charts and the pipeline step behind each number. The tag `v1.0-wolfers-dec2026` marks the code and outputs exactly as published on Dec 9, 2026.

## Shared pipeline

All analyses run on one pipeline at the repo root. Stata 17 does the analysis, R draws the publication charts, and small Python scripts fetch BLS data and manage the IPUMS cache.

```sh
git clone https://github.com/tatmanta/us-labor-market.git
cd us-labor-market
/Applications/Stata/StataBE.app/Contents/MacOS/StataBE -b do code/00_master.do
```

Run it from the repo root. By default it uses the saved BLS file (`data/raw/bls_long.csv`, pulled Dec 8, 2026), so it reproduces the published numbers. Without the IPUMS extract, steps 01-09 run and the master stops with a message that says what is missing. With the extract in `data/raw/ipums/`, the full run takes about 5 minutes on a MacBook. [REPRODUCE.md](REPRODUCE.md) has the options, the expected outputs and the last verification.

| Step | File | What it does |
|---|---|---|
| 01 | `code/01_import.do` | BLS long file to a monthly panel |
| 02-09 | `code/02_*.do` to `code/09_*.do` | Wolfers replication, U-3 decomposition, older workers, labor-force split, immigration scenarios, Monte Carlo causes, job quality |
| 10 | `code/10_ipums_flows.do` | IPUMS-CPS matched flows, exit reasons, full-time employment, multiple jobs |
| 11 | `code/11_inflow_outflow.do` | BLS flows: fewer people losing jobs vs more finding them |
| 12 | `code/12_ui_exhaustion.do` | IPUMS + DOL: do people stop looking when benefits run out? |
| 13-14 | `code/13_causes_ranked.do`, `code/14_post_charts.do` | Ranked-causes chart and Stata drafts of the post charts |
| R | `code/r/post_charts.R` | The 5 published charts, from Stata's outputs (no estimation in R) |

### Software

- Stata 17.0 BE. No SSC packages; the helper ados and scheme are in `code/`.
- R 4.6.1 with ggplot2, ggdist, ggtext, patchwork, ragg, svglite, systemfonts, haven, dplyr, tidyr, png, scales (versions in REPRODUCE.md). The master looks for `/usr/local/bin/Rscript`; set `global RSCRIPT "<path>"` before running if yours is elsewhere.
- Python 3.13, standard library only for `fetch_bls.py` and `ipums_cache.py`. `brand_fig.py` (optional logo stamping) needs Pillow and runs only if `~/.venvs/unemp2026` exists.
- macOS fonts: the charts use Helvetica Neue.

## Repo layout

```
.
├── README.md                 this overview
├── REPRODUCE.md              how to rerun, expected outputs, last verification
├── CHANGELOG.md
├── LICENSE                   MIT (code)
├── DATA_LICENSE.md           data sources, terms, IPUMS extract spec and citation
├── analyses/
│   └── 2026-12-wolfers-check/README.md
├── code/
│   ├── 00_master.do          runs everything
│   ├── 01_import.do ... 14_post_charts.do
│   ├── savefig.ado, figs.ado, scheme-ttpost.scheme
│   ├── fetch_bls.py, ipums_cache.py, brand_fig.py, cpi_update.py, series.csv
│   ├── r/post_charts.R       the 5 published charts
│   └── helpers/              interactive viewers (view_*.do, 00_quickstart.do)
├── data/
│   ├── raw/                  BLS, Census, CBO, DOL, SSA files (IPUMS not included)
│   └── clean/                built by the pipeline (two small files kept so R can redraw the charts)
├── output/
│   ├── tables/               all result tables as published
│   └── figures/r_post/       the 5 publication charts (PNG + SVG)
├── docs/FINDINGS.md          numbered findings log
├── assets/                   logo the charts stamp in the corner
└── tools/export_from_icloud.sh
```

## What this does and does not let you verify

**It lets you check the analysis.** Every number in the posts that comes from my own calculations is in `output/tables/` or printed by `code/r/post_charts.R`, and the code that made it is here. The BLS, Census, CBO and DOL steps run offline from the files in `data/raw/`. A clean rerun on Dec 9, 2026 matched all 41 saved tables and redrew the 5 charts byte-for-byte.

**It does not let you rerun the microdata steps without your own IPUMS extract.** IPUMS terms do not allow redistribution, so steps 10 and 12 need an extract you pull yourself (free registration; spec in [DATA_LICENSE.md](DATA_LICENSE.md)). Their outputs are in `output/tables/`, so steps 13, 14 and the R charts can still be checked against them.

**It does not reproduce outside figures.** Numbers the posts cite from other sources (Greenhouse, Ashby, the NY Fed, EPI, Social Security Trustees and others) are linked in the posts, not recomputed here.

**It does not test Wolfers' own code.** He did not publish a method, so the Wolfers checks are my reconstruction of his claims from his posts.

## Data and licensing

Code is MIT ([LICENSE](LICENSE)). BLS, Census, CBO, DOL and SSA data are US government works in the public domain. IPUMS-CPS microdata is not included. [DATA_LICENSE.md](DATA_LICENSE.md) lists every source, how to get it, and the IPUMS extract spec and citation.

## Limitations that apply to every analysis here

- **The household survey has sampling error.** Monthly U-3 changes smaller than about 0.2 points are within noise.
- **Population controls.** BLS re-weights the survey each January to new Census estimates. The January 2026 step moved levels a lot (about 63% of the year's aging effect arrived in that one month), so level comparisons across January are flagged in each analysis.
- **Missing October 2025.** The October 2025 survey was not collected, so there are no flows for Oct-Nov 2025 and IPUMS windows skip that month.
- **Immigrant counts.** The survey's population totals are projected from Census estimates, not measured. In 2026 the survey likely counts more immigrants than arrived, which affects levels much more than rates.
- **Data vintage.** Published results use BLS data through Nov 2026 (pulled Dec 8, 2026) and IPUMS through Oct 2026. Refreshing the data (`global FETCH 1`) will change them.

## Credits

Analysis in Stata; charts in R. Code written with Claude Code agents under Travis's direction; every result reviewed.

Author: Travis A. Tatman, [travs.blog](https://travs.blog)
