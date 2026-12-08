# QA log

Everything checked before publishing, and what was found.

## Automated
- `scripts/build.sh`: 24 data-quality checks. 23 pass, and 1 warning is documented (R07: six club-seasons finished at 161 games because of unplayed rainouts: 2021 ATL and COL, 2024 CLE and HOU, 2026 NYY and BAL).
- `scripts/mutation_test.sh`: nine injected defects, all caught by the expected checks.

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
