# IPUMS-CPS extract (not included)

Steps 10 and 12 read an IPUMS-CPS basic monthly extract saved in this folder as a Stata file, for example `data/raw/ipums/cps_00001.dta`. IPUMS terms do not allow redistribution, so pull your own at https://cps.ipums.org (free registration).

Extract used for the Dec 9, 2026 post (8,772,397 rows):

- **Samples:** basic monthly, Jan 2017 to Dec 2019 and Jan 2023 to Oct 2026. (Oct 2025 was not collected.)
- **Variables:** YEAR MONTH CPSIDP WTFINL LNKFW1MWT AGE SEX NATIVITY EMPSTAT WKSTAT UHRSWORKT MULTJOB WNLOOK IND NILFACT ASECFLAG DURUNEMP WHYUNEMP STATEFIP (IPUMS adds its default technical variables).
- **Format:** Stata (.dta). Unzip it; step 12 needs the plain `.dta`. If there are several `cps_*.dta` files, the last one alphabetically is used.

The extract is about 740 MB and is ignored by git. Citation and terms: see `DATA_LICENSE.md` at the repo root.
