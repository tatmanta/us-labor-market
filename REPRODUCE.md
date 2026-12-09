# Reproducing the results

Last verified Dec 9, 2026, in this repo layout: a full clean run (empty `output/` and `data/clean/`, saved BLS data, the IPUMS extract in `data/raw/ipums/`, no network). See "Last verification" below for the comparison with the published tables and charts.

## Software

- **Stata 17.0 BE** (`/Applications/Stata/StataBE.app`). No SSC packages. The two helper ados (`savefig`, `figs`) and the scheme live in `code/` and load through `adopath`.
- **R 4.6.1.** Packages: ggplot2 4.0.3, ggdist 3.3.3, ggtext 0.2.0, patchwork 1.3.2, ragg 1.5.2, svglite 2.2.2, systemfonts 1.3.5, haven 2.6.0, dplyr 1.2.1, tidyr 1.3.2, png 0.1.9, scales 1.4.0. The master looks for `/usr/local/bin/Rscript`; set `global RSCRIPT "<path to Rscript>"` first if yours is elsewhere. If R is missing, the master says so and skips the charts.
- **Python 3.13.** `fetch_bls.py` and `ipums_cache.py` use the standard library only. `brand_fig.py` (optional credit and logo stamp on the Stata figures) needs Pillow and runs only if `~/.venvs/unemp2026/bin/python` exists; otherwise it is skipped.
- **macOS fonts.** The charts use Helvetica Neue, and `brand_fig.py` reads `/System/Library/Fonts/HelveticaNeue.ttc`.

## Data

Everything in `data/raw/` except the IPUMS extract is in the repo. Sources and download links are in [DATA_LICENSE.md](DATA_LICENSE.md); the IPUMS extract spec is in [data/raw/ipums/README.md](data/raw/ipums/README.md).

## Run (one command)

```sh
cd us-labor-market
/Applications/Stata/StataBE.app/Contents/MacOS/StataBE -b do code/00_master.do
```

The project root is Stata's working directory (`c(pwd)`), so run the command from the folder that holds `code/`. The master creates `output/` and `data/clean/` folders as needed.

Order of steps: the BLS fetch (off by default), 01 to 09, then 10 (IPUMS, cached), then 11 to 14, then `code/r/post_charts.R`, then `brand_fig.py --all`.

Options, set before running the master (for example in an interactive session: `global FETCH 1` then `do code/00_master.do`):

| Global | Default | Effect |
|---|---|---|
| `FETCH` | 0 | 1 = refresh `data/raw/bls_long.csv` from the BLS API first. This pulls new data and changes the results. |
| `IPUMS_FORCE` | 0 | 1 = rebuild step 10 and the step 12 microdata files even if the cache is current |
| `RSCRIPT` | `/usr/local/bin/Rscript` | Path to Rscript for the chart step |

Without the IPUMS extract, steps 01-09 run and the master stops with:

```
Steps 01-09 finished. Steps 10-14 need the IPUMS-CPS extract (data/raw/ipums/cps_*.dta), which this repo does not include.
```

The published outputs of steps 10-14 are already in `output/tables/` and `output/figures/r_post/`. To restore any table a partial run overwrote, use `git checkout output/tables`.

To redraw the 5 charts without Stata, run `Rscript code/r/post_charts.R .` from the repo root. It reads the two small files kept in `data/clean/` plus `output/tables/` and `data/raw/bls_long.csv`.

## Expected outputs

- `output/tables/*.csv` and two `.dta` files (41 tables). The key ones are `headline_results.csv`, `08_causes_summary.csv` (medians -0.384 / -0.306 / +0.544 / -0.271 / -0.079) and `12_headline.csv`.
- `output/figures/*.png` and `.gph` from Stata (not tracked in git), and `output/figures/post/` with the Stata drafts of the post charts.
- `output/figures/r_post/tatman_0[1-5]_*_r.png` (2912 px wide) and `.svg`: the published charts.
- One log per do-file in `output/logs/` (not tracked).

The Monte Carlo in `08_causes.do` is deterministic (10,000 draws, `set seed 20261208`).

## Caching

Step 10 is skipped when `data/clean/ipums_prepped.dta` is newer than the extract, and its headline rows are restored from `output/tables/10_headline_cache.csv`. Step 12 rebuilds its microdata files only when they are missing. Set `global IPUMS_FORCE 1` to rebuild both.

## Not in the pipeline

- `code/helpers/view_*.do` and `code/helpers/00_quickstart.do` are interactive viewers: run one from the repo root (for example `do code/helpers/view_08.do`) to print a step's tables and open its charts.
- `code/r/p2_causes_ggplot.R` is an exploratory version of Chart 2 that writes to `output/figures/r_test/`.
- `code/cpi_update.py` fetched the Nov 2026 CPI release for a sentence in the post draft. It needs network, and its `--write` option expects a draft file that is not in this repo.

## Known caveats

1. **Unpublished cells.** `06b_excl dlf_thous` and `demp_thous` are blank (`.`) in `headline_results.csv`, in the saved outputs and in every rerun.
2. **Floating-point noise.** `12b_did.csv` and `12c_effect.csv` can differ from the saved copies in the 15th significant digit.

## Last verification

Dec 9, 2026, after the repo polish (headers, helper moves, master options): a clean run of this repo with empty `output/` and `data/clean/`, `FETCH 0`, the IPUMS extract in `data/raw/ipums/` and no network. It took about 8 minutes.

- 39 of 41 CSV tables were byte-identical to the published ones. `12b_did.csv` and `12c_effect.csv` differed only in floating-point noise (largest relative difference 5e-14). The matching `12b_did.dta` and `12c_effect.dta` differ in bytes for the same reason and because Stata stamps a save date in each file.
- All 5 R charts, PNG and SVG, were byte-identical.
- Without the extract, steps 01-09 ran, every 0* table was byte-identical, and the master stopped with the message above.
