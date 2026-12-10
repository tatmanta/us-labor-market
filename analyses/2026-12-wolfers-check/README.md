# Did unemployment fall because people gave up? (Dec 2026)

Unemployment fell from 4.5% (Nov 2025) to 4.0% (Nov 2026). Justin Wolfers argued it fell because of aging and slower immigration, not because people gave up looking ([Platypus Economics, Dec 4](https://newsletter.platypuseconomics.com/p/hiring-has-stalled-why-is-unemployment); [Dec 8](https://newsletter.platypuseconomics.com/p/no-unemployment-isnt-falling-because)). I rebuilt his analysis from BLS, Census and IPUMS-CPS data to look for holes. His claims held up.

Published post: [Spent a Tuesday Night Trying to Prove Justin Wolfers Wrong About Unemployment. Update: I Could Not.](https://travisandrewtatman.substack.com/p/wolfers-unemployment-4-percent) (Substack, Dec 9, 2026). Git tag `v1.0-wolfers-dec2026` marks the code and outputs as published.

**Updated Dec 10, 2026:** November CPI and real earnings came out. The post's pay sentence now covers the year to November (finding 8, Chart 6). Nothing else changed; no other step uses CPI.

## Findings

**1. Prime-age employment is flat, so prime-age workers are not giving up.** The share of 25-to-54-year-olds with a job has held near 80.7% since 2023. The trend since Jan 2023 is -0.03 points a year (95% CI -0.08 to +0.02).

**2. Aging and slower immigration account for most of the drop.** Contribution of each cause to the change in U-3, median of 10,000 simulations, percentage points (90% range):

| Cause | Median | 90% range |
|---|---|---|
| Aging and retirement, net of jobs that left with retirees | -0.38 | -0.72 to -0.10 |
| Slower immigration, net of jobs immigrants would have created | -0.31 | -0.60 to -0.08 |
| Fewer layoffs, net of slower hiring | -0.27 | -0.66 to +0.17 (crosses zero) |
| Fewer people starting to look for work | -0.08 | -0.09 to -0.07 |
| January 2026 re-weighting (statistical) | 0.00 | -0.05 to +0.04 |
| Normal growth in the working-age population | +0.54 | pushed U-3 up |

The ranges reflect the assumptions stated at the top of `code/08_causes.do`, not sampling intervals.

**3. Unemployment fell because fewer people lost jobs, not because more found them.** 0.85% of employed people became unemployed each month, vs 0.99% in 2017-19. Job-finding got worse: 24.6% of unemployed people found work each month, down from 27.4% (3-month averages, BLS CPS flows).

**4. People are not giving up.** Unemployed people leave the labor force less often than in 2017-19, at every age. Among 45-to-54-year-olds who stop looking, "discouraged" is about 12% of exits, the same as before the pandemic; caregiving is the top reason, as it was then.

**5. Running out of benefits barely matters.** More claimants exhaust their benefits (39% vs 36%, DOL ETA 5159), and some leave the labor force when that happens. It lowers U-3 by about 0.03 points.

**6. Fewer people work full time.** Since 2023 the prime-age full-time employment rate fell 0.6 points while the headline rate fell 0.1. Multiple jobholding was 5.4% of workers in Nov 2026, up from about 5.0% in 2017-19 and 2023.

**7. Hiring is far below what 4% unemployment normally brings.** If hiring followed its 2001-19 relationship with unemployment, employers would be making about 830,000 more hires a month (Oct 2026: actual 3.37% vs expected 3.89% of jobs). Hiring in 2025 and 2026 was the slowest since 2012.

**8. Pay after inflation is falling (added Dec 10, 2026).** In the year to November, average hourly earnings for private workers rose 3.0% and prices (CPI-U) rose 3.7%. BLS real average hourly earnings fell 0.7%, the same as in the year to September.

## Charts

![Chart 5. Employers are making about 830,000 fewer hires a month than they normally would at today's unemployment rate](../../output/figures/r_post/tatman_05_hiring-gap_r.png)

| | |
|---|---|
| ![Chart 1. Prime-age employment](../../output/figures/r_post/tatman_01_prime-age-employment_r.png) | ![Chart 2. Causes of the unemployment drop](../../output/figures/r_post/tatman_02_unemployment-drop-causes_r.png) |
| Chart 1. The share of 25-to-54-year-olds with a job has held near 80.7% since 2023. | Chart 2. Aging and slower immigration account for most of the drop; population growth pushed the other way. |
| ![Chart 3. Layoffs vs hiring](../../output/figures/r_post/tatman_03_layoffs-vs-hiring_r.png) | ![Chart 4. Full-time work](../../output/figures/r_post/tatman_04_full-time-work_r.png) |
| Chart 3. Fewer people are losing jobs, and unemployed people are finding work more slowly than in 2017-19. | Chart 4. Since 2023, full-time employment fell six times as much as total employment for 25-to-54-year-olds. |

![Chart 6. Prices are rising faster than pay again](../../output/figures/r_post/tatman_06_pay-vs-prices_r.png)

Chart 6 (Dec 10 update). Wages rose 3.0% and prices 3.7% in the year to November 2026.

SVG versions sit next to each PNG in `output/figures/r_post/`.

## Where each number comes from

| Number in the post | Step | Table or output |
|---|---|---|
| Prime-age employment ~80.7%, flat since 2023 (Chart 1) | `02_wolfers_replication.do`; chart in `r/post_charts.R` | `headline_results.csv` (02 rows) |
| Causes -0.38 / -0.31 / -0.27 / -0.08 / +0.54 (Chart 2) | `06_treadmill.do`, `07_immigration.do`, `08_causes.do` | `08_causes_summary.csv` |
| 0.85% vs 0.99% job loss; 24.6% vs 27.4% job-finding (Chart 3) | `01_import.do` flows; chart in `r/post_charts.R` (prints the values) | `data/clean/bls_monthly.dta`; flow decomposition in `11a-11c` |
| Exits lower at every age; discouraged ~12% of 45-54 exits | `10_ipums_flows.do` | `10a_flows_summary.csv`, `10b_exit_reasons.csv` |
| Benefits: 39% vs 36% exhaust; ~0.03 pt of U-3 | `12_ui_exhaustion.do` | `12_headline.csv`, `12d_dol_exhaustions.csv`, `12c_effect.csv` |
| Full time -0.6 vs headline -0.1 since 2023 (Chart 4) | `10_ipums_flows.do` | `10d_ft_epop_monthly.csv` |
| Multiple jobholding 5.4%, ~5.0% before | `01_import.do`, `09_hidden_slack.do` | `09_hidden_slack_monthly.csv` |
| ~830,000 fewer hires a month (Chart 5) | `r/post_charts.R` (prints the fit and gap) | from `data/raw/bls_long.csv` |
| Hires and quits vs 2013 and 2015; openings 4.5% vs 4.4% | JOLTS series in `data/raw/bls_long.csv`; two-4% comparison in `04_holes.do` | `04_1_two_4pct_economies.csv` |
| Wages +3.0%, prices +3.7%, pay after inflation -0.7% (Chart 6) | `fetch_pay.py` pulls the series; chart in `r/pay_chart.R` (prints the values) | `data/raw/bls_pay.csv` |

Tables are in `output/tables/`. [docs/FINDINGS.md](../../docs/FINDINGS.md) is the full numbered findings log (F1-F22) written during the analysis.

## Methods

- **Wolfers' claims.** Trend test on prime-age employment since 2023; shift-share split of the participation decline into aging and within-group change (02).
- **Labor-force split.** Nov 2025 to Nov 2026, seven age groups, not seasonally adjusted: labor-force change = population growth + aging mix + within-age behavior (06).
- **Immigration.** Census Vintage 2025 measured immigration vs what the survey implies, and the 06 split rerun under 2026 scenarios from CBO (570,000) and Brookings/AEI (-340,000 to -890,000) (07).
- **Causes.** A Monte Carlo over the assumptions I could not pin down: how many jobs leave with retirees, how many jobs immigrants create, the 2026 immigration level, the statistical part of the January re-weighting and survey noise. 10,000 draws, fixed seed; rows sum to the total in every draw (08).
- **Flows.** Steady-state unemployment from the six BLS labor-force flow rates, split into inflows and outflows (11).
- **Microdata.** IPUMS-CPS people linked month to month: exit rates and reasons by age, full-time employment, multiple jobs, and a test for a jump in labor-force exits right after state benefits run out, against a placebo group (10, 12).
- **Hiring gap.** A 2001-19 fit of annual hires on unemployment (hires = 4.50 - 0.147 x UR, R² 0.84), applied to the 3-month average unemployment rate; gap times average payroll jobs over the last 12 months.

## Limitations

- **Reconstruction.** Wolfers did not publish a method, so the checks of his claims are my reconstruction from his posts.
- **January 2026 re-weighting.** About 0.36 points of the "aging" in participation arrived in the January 2026 population-control step, and 63% of the year's aging effect on the labor force came in that one month. Excluding it, aging for the year is in line with 2016-2024.
- **Missing October 2025 survey.** There are no BLS flows for Oct-Nov 2025, so the flow windows cannot match Nov-to-Nov exactly; a Nov-aligned window gives the same story.
- **Immigrant overcount.** The survey implies about 1.5 million net immigrants in 2026, above every published estimate. If immigration stalled, the immigration share of the labor-force decline is larger than the survey shows. U-3 itself (3.78% NSA) does not move across scenarios.
- **Sampling error** of about 0.2 points on monthly U-3.
- **Assumption-driven ranges.** The Chart 2 ranges come from stated priors. The share of retirees' jobs that get refilled could not be measured: the IPUMS proxy was uninformative (0.01, 95% CI -0.34 to 0.35).
- **Benefit test.** Reported unemployment duration heaps at 26 and 52 weeks, individual entitlements are often shorter than the state maximum, fewer than half of the unemployed receive benefits, and the 2018 state limits are approximate.
- **Hiring gap is descriptive.** It rests on 19 annual points (2001-19). Aging and lower immigration may lower job churn on their own, so part of the gap may be structural.
- **IPUMS weights.** Microdata use final weights, not BLS composite weights. Oct 2026: U-3 3.96% (IPUMS) vs 3.93% (BLS, NSA).
