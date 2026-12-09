# Data sources and terms

The code in this repo is MIT licensed (see `LICENSE`). The data files are not covered by that license. Their terms are below.

## Included files (public domain US government works, except where noted)

| File | Source | How to get it |
|---|---|---|
| `data/raw/bls_long.csv`, `bls_labels.csv` | Bureau of Labor Statistics, Public Data API v2: CPS, CES and JOLTS, 2000 to Nov 2026 (pulled Dec 8, 2026). Series list in `code/series.csv`. | `python3 code/fetch_bls.py --force` (optional free key in `BLS_API_KEY`) |
| `data/raw/census/NST-EST2025-ALLDATA.csv` | Census Bureau, Vintage 2025 national and state population estimates | https://www2.census.gov/programs-surveys/popest/datasets/2020-2025/state/totals/ |
| `data/raw/census/cbo.txt` | Congressional Budget Office, *The Demographic Outlook: 2026 to 2056* (Jan 2026), text of the report | https://www.cbo.gov/publication/61879 |
| `data/raw/census/nim_2026_scenarios.csv` | Four 2026 net-immigration scenarios compiled from Census, CBO and Brookings/AEI (Dec 2026), with a source and URL on each row | Compiled by hand; sources in the file |
| `data/raw/dol/ar5159.csv`, `ar539.csv` | Department of Labor, ETA 5159 and ETA 539 unemployment insurance reports | https://oui.doleta.gov/unemploy/csv/ |
| `data/raw/dol/state_max_weeks.csv` | State maximum benefit weeks, compiled from the Center on Budget and Policy Priorities table (updated Nov 17, 2026). 2018 values are approximate; each row says so. | https://www.cbpp.org/research/economy/how-many-weeks-of-unemployment-compensation-are-available |
| `data/raw/ssa/TRTables_TR2026.xlsx` | Social Security Administration, 2026 Trustees Report tables (Table IV.B4) | https://www.ssa.gov/oact/TR/ |

BLS, Census, CBO, DOL and SSA data are works of the US federal government and are in the public domain in the United States. The two hand-compiled files list facts with their sources; CBPP's table is the source for the 2026 benefit weeks.

`data/raw/epi/README.md` records the Economic Policy Institute productivity-pay figures cited in the post. EPI's data file is not included; download it from https://www.epi.org/productivity-pay-gap/.

Derived files (`output/tables/`, `data/clean/bls_monthly.dta`, `data/clean/08_draws.dta`, the charts) are released under CC BY 4.0, with the same source credits.

## Not included: IPUMS-CPS microdata

Steps 10 and 12 use IPUMS-CPS basic monthly microdata. The IPUMS terms of use do not allow redistribution, so the extract is not in this repo. Register at https://cps.ipums.org and pull:

- **Samples:** basic monthly, Jan 2017 to Dec 2019 and Jan 2023 to Oct 2026
- **Variables:** YEAR MONTH CPSIDP WTFINL LNKFW1MWT AGE SEX NATIVITY EMPSTAT WKSTAT UHRSWORKT MULTJOB WNLOOK IND NILFACT ASECFLAG DURUNEMP WHYUNEMP STATEFIP
- **Format:** Stata (.dta), saved as `data/raw/ipums/cps_00001.dta` (any `cps_*.dta` name works)

Tables in `output/tables/` built from the extract (10* and 12*) are aggregate statistics, which IPUMS allows to be published with a citation.

IPUMS asks that work using its data cite it. The Dec 9, 2026 post used an extract pulled Dec 8, 2026 from IPUMS CPS Version 14.0 (current since Nov 18, 2026). If you pull your own extract, cite the version shown on your extract page.

> Sarah Flood, Miriam King, Renae Rodgers, Steven Ruggles, J. Robert Warren, Daniel Backman, Annie Chen, Grace Cooper, Stephanie Richards, Megan Schouweiler, and Michael Westberry. IPUMS CPS: Version 14.0 [dataset]. Minneapolis, MN: IPUMS, 2026. https://doi.org/10.18128/D030.V14.0
