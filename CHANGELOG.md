# Changelog

## v1.1-cpi-dec2026 (Dec 10, 2026)

November CPI update to the Dec 9 post. Nothing in the Stata pipeline changed.

- `code/fetch_pay.py`: pulls average hourly earnings, CPI-U and real average hourly earnings from the BLS API into `data/raw/bls_pay.csv`.
- `code/r/pay_chart.R`: Chart 6, wages vs. prices, 2015 to Nov 2026 (wages +3.0%, prices +3.7%, pay after inflation -0.7%).
- Analysis README: finding 8 and Chart 6. Export script and `.gitignore` include Chart 6 and `bls_pay.csv`.
- `DATA_LICENSE.md`: IPUMS citation filled in (IPUMS CPS Version 14.0, extract pulled Dec 8, 2026).
- `LICENSE`: plain MIT text only, so GitHub detects the license. The code/data split is explained in the README and `DATA_LICENSE.md`.

## v1.0-wolfers-dec2026 (Dec 9, 2026)

First public release: the code and outputs behind the Dec 9, 2026 Substack post, [Spent a Tuesday Night Trying to Prove Justin Wolfers Wrong About Unemployment. Update: I Could Not.](https://travisandrewtatman.substack.com/p/wolfers-unemployment-4-percent)

- Shared pipeline: Stata steps 01-14, R publication charts, BLS fetch and IPUMS cache helpers.
- Analysis folder `analyses/2026-12-wolfers-check/` with findings, the 5 charts and the step behind each number.
- 41 result tables and the 5 charts as published. BLS data through Nov 2026 (pulled Dec 8, 2026); IPUMS-CPS through Oct 2026.
- Repo changes from the working copy, none of which change a result: standard file headers, viewers moved to `code/helpers/`, the BLS refresh off by default, a clear stop when the IPUMS extract is missing, a configurable Rscript path, personal paths and a dead chart block removed.
