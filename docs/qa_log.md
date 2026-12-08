# QA log

Everything checked before publishing, and what was found.

## Automated
- `scripts/build.sh`: verifies `data/SHA256SUMS`, then runs 37 data-quality checks. 34 pass, and 3 warnings are documented below (R07, H02, X06).
- `scripts/mutation_test.sh`: 15 injected defects, all caught by the expected checks.
- CI rebuilds from scratch and fails if any committed file in `outputs/` differs from the rebuilt one.

## Independent recomputation
These key figures were recomputed in plain Python straight from the raw files, without the database, and matched exactly:
- 2022 and 2026 payroll-to-wins correlation (0.632, 0.297)
- 2026 floor gap ($661.8M) and cap excess ($507.8M)
- 2026 payroll Gini (0.229) and Noll-Scully ratio (1.70)

## Defects found and fixed during development
| # | Issue | Fix |
|---|---|---|
| 1 | The floor-club scorecard joined `mart.cap_floor_exposure` without filtering on proposal. The view holds two proposals, so every club's totals doubled (for example, Milwaukee showed 10 postseason appearances instead of 5). | Added the proposal filter, and added check C06 (exposure view unique per proposal x club) plus C07 (mart totals tie back to core). |
| 2 | The 2026 Spotrac page has an extra "Space" column. A positional parser would have read the tax bill into the wrong field for 2026 only. | The staging view looks up every field by header name. |
| 3 | The MLB API uses `AZ`, `CWS`, `ATH`, while Spotrac uses `ARI`, `CHW`, `OAK`/`ATH`. | Added an effective-dated crosswalk to MLB team IDs, and check C02 ensures exactly one mapping per code-season. |
| 4 | A failed analysis query left an empty CSV in `outputs/`. | Each query now writes to a temp file and is moved into place only on success. |

## Reconciliation to MLB's published figures
The modeled club lists match MLB exactly: 12 clubs below the floor, 8 above the cap. The dollar totals differ: floor +$25.8M (+4.1%), cap −$20.2M (−3.8%). A uniform offset of about $2.2–2.5M per club would explain both, but it would move Atlanta ($257.5M) above the cap, and MLB does not list Atlanta. Conclusion: the differences are club-specific (Spotrac's estimates versus MLB's official CBT figures), not a systematic bias. Findings are reported on Spotrac's figures with this tolerance stated.

## Spot checks against public facts
- World Series champions derived from postseason game data: 2021 ATL, 2022 HOU, 2023 TEX, 2024 LAD, 2025 LAD, 2026 MIL. These match public results.
- The 2026 CBT threshold ($244M) and prior thresholds match Spotrac's published values.

## Statistical reliability and contract reference (added 2026-12-08)

- `10_statistical_reliability.sql`: Fisher-z 95% intervals for r, t-tests, and 95% intervals for slopes. 2023 and 2026 single-season correlations are not significant at 5%. Pooled, between-club and within-club models are all significant.
- `ref.notable_contracts`: 11 contracts entered by hand from news reporting. Each row has at least one source URL (AP, ESPN, FanGraphs, MLB.com, The Athletic, CBS Sports and others; no Wikipedia or social media). Checks K01 and K02 validate the values and dates.
- Known conflict: Blake Snell's deferred amount is reported between $60M and $66M. The table uses ESPN's $66M, and his payout years are left blank because the sources do not give them.
- Skubal's contract was finalized Nov. 25, 2026, and Suzuki's on Dec. 1, 2026, both before the Dec. 2 lockout.

## 20-season extension (added 2026-12-08)

- Source choice: Spotrac's 2011-2020 tax pages were tested and rejected. The 2011 page parsed into garbled rows and 2012-2018 returned no club rows. An earlier third-party payroll table was also dropped. Cot's Baseball Contracts (Baseball Prospectus) club pages replaced both for 2006-2026.
- Cot's vs AP official luxury-tax payroll: checks X04 and X05 compare Spotrac with Cot's AP year-end CBT figures for 2021-2025. Median difference 0.00%, largest 3.03% (2024), Spearman rank correlation at least 0.999 each season, league totals $27.465B vs $27.469B.
- Warning H02: Cot's published opening-day rank disagrees with the rank recomputed from its own dollars in two cases, Baltimore 2012 (published 12, recomputed 20) and Minnesota 2014 (18 vs 23). The dollar figures match USA Today's payroll reporting, so the study uses the dollars. Check H04 confirms 96.5% of ranks agree within one place.
- Warning X06: Cot's 2026 opening-day payroll for Cleveland is 15.1% above AP's figure. The Dodgers (+0.2%), Mets (+0.7%) and Cardinals (-1.1%) match within 1.1%. The Cleveland figure is kept as published, and the difference is disclosed.
- Warning R07: 42 club-seasons from 2006-2026 played a different number of games than scheduled, from tiebreaker (163rd) games and unplayed rainouts. Check R08 confirms no club is more than two games off, so no standings rows are lost or duplicated.
- 2020: `dim_season` records 60 scheduled games and a 16-club postseason. Payroll in 2020 is Cot's prorated figure. Pooled results exclude 2020 and report the with-2020 figure alongside.
- 2026 year-end payrolls in Cot's are rounded provisional values. They are used only for the 2026 year-end index, not for the 2012-2025 reverse-causality test.
- The team crosswalk gained 30 Cot's slug rows, valid from 2006. Line endings in the crosswalk were normalized from CRLF to LF after a mutation test exposed a mismatch.
- Baseball-Reference player seasons (117 rows) were checked against plausible ranges (B02), and Rendon's games and Strasburg's starts were matched to the contract reference (B03).
