# MLB Payroll, Competitive Balance, and the Proposed 2028 Salary Floor

**Read the report:** [michaeluretzky.github.io/mlb-payroll-competitive-balance](https://michaeluretzky.github.io/mlb-payroll-competitive-balance/)

A PostgreSQL case study built around the 2026 MLB lockout. The St. Louis Cardinals are my favorite team, and they are one of the 12 clubs MLB says would fall below the proposed floor. That is why they are the case example throughout.

The study uses two layers of real public data:

- A 21-season view, 2006-2026: opening-day payroll and results for 630 club-seasons.
- A detailed view, 2021-2026: luxury-tax (CBT) payroll, tax status and results for 180 club-seasons.

It answers five questions:

1. How much does payroll buy in wins and postseason access, how sure can we be, and has that changed over 20 years?
2. What would MLB's proposed 2028 cap ($258.2M) and floor ($180.2M) mean for each club, and how do they compare with other options?
3. How do deferred salary and long guarantees change what a payroll number means?
4. What does the lockout mean for players, especially minor leaguers?
5. What should a club below the floor, such as the Cardinals, do about it?

The project is laid out like a production analytics workflow: raw data as received, typed staging, a conformed dimensional model, analysis marts, 37 automated data-quality checks, confidence intervals on every payroll-wins estimate, 15 mutation tests that prove those checks catch real defects, and a CI build that rebuilds everything from scratch and confirms the committed outputs match.

![World Series titles and postseason rate by opening-day payroll quartile, 2006-2026 excluding 2020](docs/img/quartile_outcomes.png)

## Context

MLB locked out its players at 12:01 a.m. ET on December 2, 2026, after the collective bargaining agreement expired ([MLB.com](https://www.mlb.com/news/mlb-lockout-begins-december-2-2026)). The league's latest proposal would start a hard cap of $258.2M and a floor of $180.2M in 2028, measured on luxury-tax (CBT) payroll using average annual values ([AP](https://apnews.com/article/cedff9da96b0ed9ad3a340e3a012d700)). A club could fall as low as 90% of the floor ($162.18M) in 2028, but must spend the full floor amount across a three-season window ([AP](https://apnews.com/article/cedff9da96b0ed9ad3a340e3a012d700)). MLB says that, based on 2026 end-of-season payrolls, 12 clubs, including the Cardinals, would need to add a combined $636M to reach the floor, and 8 clubs would need to cut a combined $528M to get under the cap ([MLB.com](https://www.mlb.com/news/mlb-increases-cap-and-floor-in-latest-proposal-sets-2028-target)).

> **2020 was not a normal season.** Clubs played 60 games, salaries and the luxury tax were prorated, and 16 clubs made the postseason ([Cot's CBA history](https://legacy.baseballprospectus.com/compensation/cots/league-info/cba-history/)). In 2020, payroll and winning had almost no measurable link (r = 0.15, 95% CI -0.22 to 0.49). Every pooled 2006-2026 result below excludes 2020 unless it says otherwise. Including it changes the pooled correlation only from 0.363 to 0.350.

## Executive summary

- Payroll matters, but less than the debate suggests. Over 20 full seasons (2006-2026 excluding 2020, 600 club-seasons), opening-day payroll explains about 13% of the variation in win percentage (r = 0.36, 95% CI 0.29-0.43). A 25% higher payroll than the league average goes with about 2.7 more wins per 162 games. The link holds on run differential (r = 0.38) and Pythagorean record (r = 0.38), not just wins.
- The relationship is stable and noisy. Every full-season era from 2006 to 2026 shows r between 0.32 and 0.42, but 11 of the 21 single seasons, including 2023 and 2026, are not statistically significant on their own.
- Payroll is mostly set before results, so the link is not just winners adding salary. Opening-day and year-end payroll correlate at 0.97. In-season payroll changes have no significant link to winning (r = 0.07, 95% CI -0.03 to 0.17).
- The advantage sits at the very top. Since 2006, the top payroll quartile won 10 of 20 World Series and made the postseason 51% of the time. The bottom quartile won none, and the third and fourth quartiles averaged nearly the same wins (77.7 and 77.1 per 162).
- Spending is the most concentrated it has been in 21 seasons. In 2026, the five biggest payrolls spent 29.3% of league opening-day payroll, up from 24.2% in 2018. On-field parity still improved from 2021 to 2026, and Milwaukee won the 2026 World Series with the 19th-highest luxury-tax payroll (20th on opening day).
- Low payrolls are not explained by low revenue alone. In 2025, MLB clubs spent 49.1% of Forbes-estimated revenue on luxury-tax payroll. Miami (27.2%), Pittsburgh (32.9%), Tampa Bay (35.7%), the Athletics (36.9%) and Cleveland (38.0%) spent the lowest shares, and Forbes estimates each had positive operating income.
- The Cardinals' gap is new. St. Louis spent at or above the league average on opening day every season from 2006 to 2024, then fell to 0.57x in 2026, its lowest in 21 seasons. It now needs +$73.0M (+68%) to reach the floor.
- A floor does most of the work without a cap. A floor alone would cut the top-to-bottom payroll ratio from 5.13x to 2.40x and add $662M of player pay. MLB's cap-and-floor would cut it to 1.43x, but also remove $508M from the top clubs. The 2026 luxury tax ($490M) would cover about 74% of the floor gap.
- A contract-length limit works without a cap. MLB's proposal would hold free agents who change teams to five years (six to re-sign). In the study's long contracts, the four failed deals cost $290.9M (at headline average salary) after year five for -2.3 bWAR combined. A limit cuts that tail risk but not early injury risk, and it ends deals that work, such as Betts's.
- A cap has real costs. The NHL lost its entire 2004-05 season over one and locked out again in 2012-13, and its players gave up pay through escrow. MLB's last cap proposal, in 1994, cost the World Series. Twenty-one seasons into its cap, the NHL has had no more different champions than MLB (13 each from 2006 to 2026), and it still needed new rules in 2025 to stop LTIR workarounds and deferrals.
- Headline contract values overstate what counts, and long deals are risky. Ohtani's $700M deal counts about $46M a year toward the tax, not $70M. On Baseball-Reference WAR, the Rendon, Strasburg and Chris Davis deals each returned $176M-$228M less than their cost at market rates.

## Data sources

| Source | What it provides | Grain | Seasons | Retrieved |
|---|---|---|---|---|
| [Cot's Baseball Contracts](https://legacy.baseballprospectus.com/compensation/cots/) (Baseball Prospectus), one page per club | Opening-day payroll and rank, year-end 40-man payroll, AP luxury-tax payroll (2012+) | Club-season | 2006-2026 | 2026-12-08 |
| [Spotrac MLB Tax Tracker](https://www.spotrac.com/mlb/tax/_/year/2026) | CBT payroll, tax status, estimated tax bill, payroll components, threshold | Club-season | 2021-2026 | 2026-12-05 |
| [MLB Stats API](https://statsapi.mlb.com/api/v1/standings?leagueId=103,104&season=2026&standingsTypes=regularSeason) standings and postseason schedule | Wins, losses, runs, division titles, every postseason game | Club-season, game | 2006-2026 | 2026-12-08 |
| [Baseball-Reference](https://www.baseball-reference.com/) player pages | bWAR, OPS+, ERA+, games, plate appearances, starts, innings | Player-season | Contract years | 2026-12-08 |
| [FanGraphs](https://blogs.fangraphs.com/what-are-teams-paying-for-a-win-in-free-agency-2026-edition/) | Free-agent market price per WAR, by season | Season | 2016-2026 | 2026-12-08 |
| [Forbes](https://www.forbes.com/lists/mlb-valuations/) team valuations | Revenue and operating income (estimates) | Club | 2025 | 2026-12-08 |
| [AP](https://apnews.com/article/f824291a93bca89a0cf82e953a67e6ce) opening-day payroll reporting | Independent check on Cot's opening-day figures | Club | 2026 sample | 2026-12-08 |
| Contract reporting from [AP](https://apnews.com/article/ohtani-dodgers-deferred-27aa3212bac2c454d4ef814d7fea0291), [ESPN](https://www.espn.co.uk/mlb/story/_/id/42815541/mlb-offseason-2024-25-free-agency-los-angeles-dodgers-deferrals-1-billion-snell-ohtani), [FanGraphs](https://blogs.fangraphs.com/the-value-of-deferred-money-in-the-chris-davis-deal/) and others (one source URL per row) | Deferred amounts, payout windows, luxury-tax values for 11 notable contracts | Contract | - | 2026-12-08 |
| [MLB.com proposal coverage](https://www.mlb.com/news/mlb-increases-cap-and-floor-in-latest-proposal-sets-2028-target) and [fact sheet](https://www.mlb.com/level-the-playing-field/fact-sheets/transition-proposal) | Cap, floor, affected club lists, MLB's reported dollar totals | Proposal | 2028 | 2026-12-05 |

Raw files are committed unchanged in `data/raw/`, and curated reference data is in `data/reference/`. `data/SHA256SUMS` fingerprints every input file, and the build stops if any file changes.

Two sources were tested and rejected: Spotrac's 2011-2020 pages (the 2011 page parsed incorrectly and 2012-2018 returned no rows) and an earlier third-party payroll table. Cot's replaced both. See [docs/qa_log.md](docs/qa_log.md).

## Data model

```mermaid
erDiagram
    dim_franchise ||--o{ fct_team_season_payroll : "mlb_team_id"
    dim_franchise ||--o{ fct_team_season_results : "mlb_team_id"
    dim_season    ||--o{ fct_team_season_payroll : "season"
    dim_season    ||--o{ fct_team_season_results : "season"
    dim_franchise ||--o{ fct_team_season_payroll_history : "mlb_team_id"
    dim_season    ||--o{ fct_team_season_payroll_history : "season"
    team_code_crosswalk }o--|| dim_franchise : "maps source codes"
    cba_proposal  ||--o{ mlb_reported_impact : "proposal_id"
    cba_proposal  ||--o{ mlb_reported_clubs : "proposal_id"

    dim_franchise { int mlb_team_id PK  text current_abbreviation  text league_name  text division_name }
    dim_season { int season PK  numeric cbt_threshold_usd  int scheduled_games  bool is_short_season  int postseason_clubs }
    fct_team_season_payroll_history { int season PK  int mlb_team_id PK  numeric opening_day_payroll_usd  numeric year_end_payroll_usd  numeric ap_cbt_payroll_usd }
    fct_team_season_payroll { int season PK  int mlb_team_id PK  numeric cbt_payroll_usd  numeric est_tax_bill_usd  text cbt_status }
    fct_team_season_results { int season PK  int mlb_team_id PK  int wins  int losses  int run_differential  bool made_postseason  bool won_world_series }
    cba_proposal { text proposal_id PK  int effective_season  numeric cap_usd  numeric floor_usd }
```

| Schema | Purpose | Objects |
|---|---|---|
| `raw` | Source payloads exactly as received | `spotrac_cbt_lines` (one row per source line), `mlb_api_docs` (JSONB), `cots_payroll`, `bref_player_seasons` |
| `ref` | Curated reference data | team-code crosswalk, CBT thresholds 2006-2026, proposals, MLB-reported impacts, notable contracts, Forbes revenue, FanGraphs $/WAR, AP opening-day sample |
| `stg` | Parsed and typed, one view per source grain | `spotrac_cbt_payroll`, `cots_payroll`, `mlb_standings`, `mlb_postseason_team_games`, `bref_player_seasons` |
| `core` | Conformed star schema with enforced PK/FK/CHECK constraints | 2 dimensions, 3 facts |
| `mart` | Analysis-ready views | `team_season` (2021-2026), `team_season_long` (2006-2026), `cap_floor_exposure` |
| `qa` | Test results | `check_results` |

Design choices worth noting:

- Franchises are keyed on MLB's stable team ID, not the abbreviation. Oakland (`OAK`, 2021–2024) and the Athletics (`ATH`, 2025–2026) stay one franchise through a crosswalk with effective dates.
- The Spotrac parser looks up columns by header name, not by position. The 2026 page added a "Space" column, which would have silently shifted every positional field.
- JSON is parsed in SQL with `jsonb_array_elements` and `jsonb_each`. Postseason games are deduplicated on `gamePk` because suspended games can appear twice in the schedule.
- Win and payroll measures are computed within each season (payroll index, z-score, quartile, wins versus payroll expectation), so 2006 and 2026 dollars can be compared fairly without an inflation adjustment.
- `dim_season` stores each season's scheduled games and postseason field size, so 2020 (60 games, 16 clubs) and format changes are handled by data, not hard-coded exceptions.

Full column definitions are in [docs/data_dictionary.md](docs/data_dictionary.md).

## Data quality

`sql/tests/data_quality_checks.sql` runs 37 checks after every build. Any failed `error` check stops the build.

| Group | Examples |
|---|---|
| Completeness and grain | 30 clubs in every season 2006-2026; every source code maps to exactly one franchise; no rows lost between layers; no join fan-out; mart totals tie back to core |
| Validity | Payroll within a plausible band; tax status consistent with payroll vs threshold; player stats within plausible ranges |
| Internal consistency | League wins = league losses; run differential nets to zero; one champion per season; postseason field matches each season's format (8, 10, 16 in 2020, 12) |
| Cross-source reconciliation | Spotrac W-L matches the official MLB record; Cot's published payroll ranks match ranks recomputed from its dollars; Spotrac matches AP's year-end luxury-tax payrolls; Cot's matches AP's opening-day figures; modeled floor and cap club lists match MLB's lists exactly |
| Continuity | The Athletics' relocation keeps one continuous franchise |
| Contract reference | Deferred and luxury-tax values never exceed the headline value; payout dates are complete and in order; every row has a source; games match Baseball-Reference |

Current result: 34 checks pass and 3 warnings are documented in [docs/qa_log.md](docs/qa_log.md):

- R07: 42 club-seasons played a game more or less than scheduled (tiebreaker games and unplayed rainouts, not data loss).
- H02: Cot's published opening-day ranks for Baltimore 2012 and Minnesota 2014 disagree with its own dollar figures. The dollars match USA Today, so the study uses the dollars.
- X06: Cot's 2026 opening-day payroll for Cleveland is 15% above AP's figure. The Dodgers, Mets and Cardinals match AP within 1.1%.

`scripts/mutation_test.sh` injects 15 known defects, such as a dropped row, a wrong win total, an overlapping code mapping, a payroll typo, a missing 2006 club, or a deferral larger than its contract, and confirms the expected checks fail each time. All 15 are caught.

### Reconciliation to MLB's numbers

| Side | MLB clubs | Modeled clubs | MLB total | Modeled total | Variance |
|---|---|---|---|---|---|
| Floor | 12 | 12 | $636.0M | $661.8M | +4.1% |
| Cap | 8 | 8 | $528.0M | $507.8M | −3.8% |

The club lists match exactly, but the dollar totals differ by about 4%. A single uniform adjustment of roughly $2.2–2.5M per club would close both gaps. That adjustment would also push Atlanta ($257.5M) over the cap, though, and MLB does not list Atlanta. So the differences are club-specific, likely from timing or AAV calculation differences between Spotrac's estimates and MLB's official CBT figures, not a systematic offset. All 2021-2026 club-level numbers below use Spotrac's figures. Analysis 14 compares Spotrac with AP's official year-end luxury-tax payrolls for 2021-2025: the median difference is 0.00%, the largest is 3.0%, and the rank correlation is at least 0.999 every season. Treat them as accurate to within a few million dollars per club. See [docs/qa_log.md](docs/qa_log.md).

## Findings

### 1. Twenty seasons of payroll and winning (2006-2026)

`sql/analysis/12_long_run_payroll_vs_wins.sql` uses opening-day payroll relative to the league average in each season.

| Sample | Club-seasons | r with win % (95% CI) | r with run differential | Wins per 162 from +25% payroll |
|---|---|---|---|---|
| 2006-2026 excluding 2020 | 600 | 0.363 (0.291 to 0.430) | 0.382 | 2.7 |
| 2006-2026 including 2020 | 630 | 0.350 (0.280 to 0.417) | 0.375 | 2.7 |
| 2006-2011 (8-team postseason) | 180 | 0.420 (0.291 to 0.533) | 0.439 | 2.7 |
| 2012-2016 CBA | 150 | 0.326 (0.175 to 0.462) | 0.293 | 2.4 |
| 2017-2019 | 90 | 0.323 (0.124 to 0.497) | 0.370 | 3.6 |
| 2020 (60 games) | 30 | 0.152 (-0.220 to 0.486) | 0.260 | 1.6 |
| 2021-2026 | 180 | 0.370 (0.237 to 0.490) | 0.414 | 2.8 |

![Correlation between opening-day payroll and win percentage by season, with 95% confidence intervals](docs/img/long_run_correlation.png)

The relationship has not grown or faded much in 20 years. The strongest single seasons were 2016 (r = 0.62) and 2022 (0.59). Eleven seasons are not significant on their own: 2008, 2010, 2012-2015, 2017, 2018, 2020, 2023 and 2026. WAR and wins are not the only lens: run differential and Pythagorean record, which strip out some one-run luck, give the same answer.

Outcomes by opening-day payroll quartile, 2006-2026 excluding 2020 (`sql/analysis/21_long_run_quartiles.sql`):

![World Series titles and postseason rate by opening-day payroll quartile, 2006-2026 excluding 2020](docs/img/quartile_outcomes.png)

| Payroll quartile | Wins per 162 | Postseason rate | World Series titles |
|---|---|---|---|
| 1 (top) | 86.9 | 50.6% | 10 of 20 |
| 2 | 81.4 | 30.6% | 7 |
| 3 | 77.7 | 25.0% | 3 |
| 4 (bottom) | 77.1 | 23.6% | 0 |

### 2. Is it payroll causing wins, or wins causing payroll?

Contenders add salary at the trade deadline and sellers shed it, so a year-end payroll partly reflects results. `sql/analysis/13_opening_day_vs_year_end_payroll.sql` separates the two for 2012-2025 (excluding 2020, 390 club-seasons).

| Measure | r with win % (95% CI) |
|---|---|
| Opening-day payroll index (set before games are played) | 0.353 (0.263 to 0.437) |
| Year-end luxury-tax payroll index (AP) | 0.424 (0.338 to 0.502) |
| In-season change (year-end minus opening day) | 0.069 (-0.031 to 0.167) |

Opening-day and year-end payroll correlate at 0.974, so payroll is mostly set before results. In-season moves add a little, but that link is not significant. Most of the relationship runs from payroll set in advance to wins, not the reverse. This narrows, but does not remove, the causality question: richer clubs may also have better front offices and player development.

### 3. The 2021-2026 detail: weak and uneven

| Season | r (95% CI) | R² | Wins per $10M (95% CI) | Significant at 5%? |
|---|---|---|---|---|
| 2021 | 0.50 (0.17 to 0.73) | 0.25 | 1.31 (0.44 to 2.18) | Yes |
| 2022 | 0.63 (0.35 to 0.81) | 0.40 | 1.50 (0.79 to 2.21) | Yes |
| 2023 | 0.22 (−0.16 to 0.54) | 0.05 | 0.40 (−0.30 to 1.11) | No |
| 2024 | 0.47 (0.13 to 0.71) | 0.22 | 0.80 (0.21 to 1.38) | Yes |
| 2025 | 0.54 (0.23 to 0.76) | 0.30 | 0.78 (0.32 to 1.25) | Yes |
| 2026 | 0.30 (−0.07 to 0.59) | 0.09 | 0.38 (−0.09 to 0.84) | No |
| Pooled (relative payroll, n = 180) | 0.44 (0.32 to 0.55) | 0.20 | 1.51 per +10% of league average (1.06 to 1.96) | Yes |

These use luxury-tax payroll, which includes in-season moves, so they run a little higher than the opening-day results in finding 1.

### Statistical reliability

`sql/analysis/10_statistical_reliability.sql` adds Fisher-z confidence intervals for each correlation, t-tests, and 95% intervals for each slope. It also turns each slope into the expected wins from closing the Cardinals' $73M gap.

| Model | n | r (95% CI) | Wins from +$73M (95% CI) |
|---|---|---|---|
| 2026 season only | 30 | 0.30 (−0.07 to 0.59) | 2.7 (−0.7 to 6.2) |
| Pooled club-seasons | 180 | 0.44 (0.32 to 0.55) | 5.3 (3.7 to 6.8) |
| Between clubs (six-season averages) | 30 | 0.57 (0.26 to 0.77) | 5.4 (2.4 to 8.4) |
| Within clubs (each club vs its own average) | 180 (df 149) | 0.23 (0.09 to 0.37) | 4.8 (1.6 to 8.0) |

The pooled rows are not independent, since each club appears six times. The between-club and within-club models address that. Both stay positive and significant. The within-club model is the most useful for a single club's decision: when a club spends more than its own norm, it wins more, though by less than the cross-club comparison suggests. Single seasons of 30 clubs are too noisy to rely on alone.

### 4. The edge is concentrated in the top quartile (2021-2026)

| Payroll quartile | Avg payroll | Avg wins | Postseason rate | Titles | <70-win seasons |
|---|---|---|---|---|---|
| 1 (top 8) | $278.0M | 89.5 | 68.8% | 3 | 0 |
| 2 | $205.5M | 80.4 | 29.2% | 2 | 7 |
| 3 | $147.6M | 76.4 | 31.0% | 1 | 12 |
| 4 (bottom 7) | $103.3M | 76.5 | 23.8% | 0 | 13 |

Below the top quartile, more payroll barely moves average wins. Lower payroll does sharply raise the risk of a very bad season.

### 5. Parity improved as payroll inequality grew

![On-field parity and the payroll gap, 2021-2026](docs/img/balance_vs_payroll_spread.png)

| Season | Noll-Scully | Payroll Gini | Top/bottom ratio | Champion (payroll rank) |
|---|---|---|---|---|
| 2021 | 2.24 | 0.205 | 4.62 | ATL (13) |
| 2022 | 2.27 | 0.200 | 4.59 | HOU (9) |
| 2023 | 2.03 | 0.202 | 4.58 | TEX (8) |
| 2024 | 1.93 | 0.206 | 4.21 | LAD (1) |
| 2025 | 1.81 | 0.221 | 4.80 | LAD (1) |
| 2026 | 1.70 | 0.229 | 5.13 | MIL (19) |

### 6. What the floor means for each club (2026 CBT payroll basis)

![2026 luxury-tax payroll by club against the proposed floor and cap](docs/img/floor_cap_by_club.png)

| Club | 2026 payroll | 2026 wins | To floor | % raise | To 90% minimum |
|---|---|---|---|---|---|
| Miami | $84.4M | 80 | +$95.8M | 114% | +$77.8M |
| Cleveland* | $91.0M | 85 | +$89.2M | 98% | +$71.2M |
| **St. Louis** | **$107.2M** | **77** | **+$73.0M** | **68%** | **+$55.0M** |
| Tampa Bay* | $113.2M | 98 | +$67.0M | 59% | +$49.0M |
| Chicago White Sox* | $117.6M | 84 | +$62.6M | 53% | +$44.6M |
| Washington | $123.2M | 77 | +$57.0M | 46% | +$39.0M |
| Minnesota | $137.9M | 77 | +$42.3M | 31% | +$24.3M |
| Colorado | $138.4M | 58 | +$41.8M | 30% | +$23.8M |
| Pittsburgh | $139.3M | 82 | +$40.9M | 29% | +$22.9M |
| Athletics | $144.6M | 64 | +$35.6M | 25% | +$17.5M |
| Cincinnati | $149.9M | 75 | +$30.3M | 20% | +$12.2M |
| Milwaukee* | $153.9M | 103 | +$26.3M | 17% | +$8.3M |

\* Made the 2026 postseason. Four of the 12 floor clubs did. The full 30-club table, including cap cuts, is in `outputs/05_floor_cap_exposure_2026.csv`.

### 7. Efficiency: who gets the most from each dollar (2021–2026)

Wins versus payroll expectation compares each club's wins with what its payroll predicts in that season's regression. Top three: Milwaukee +96.5, Tampa Bay +90.1, Cleveland +67.5. Bottom three: Colorado −109.5, Los Angeles Angels −77.4, Washington −66.8. St. Louis is 12th at +6.6, and its 2026 club won almost exactly what its payroll predicted (−0.1).

### 8. Spending is the most concentrated in 21 seasons

![Share of league opening-day payroll spent by the five biggest payrolls, 2006-2026](docs/img/spending_concentration.png)

`sql/analysis/16_spending_concentration.sql` measures how league opening-day payroll is shared out. In 2026, the five biggest payrolls spent 29.3% of the total, the highest of the 21 seasons, and the Herfindahl index reached 399 (an equal split is 333). The low point was 2018 (24.2%, HHI 363). The top-to-bottom ratio was higher in 2006 (12.98x) because the lowest payrolls were then much lower, but money at the top is now more concentrated than at any point since 2006.

### 9. Spending versus revenue (2025)

`sql/analysis/15_payroll_vs_revenue_2025.sql` divides 2025 luxury-tax payroll by Forbes-estimated revenue. Forbes revenue is net of revenue sharing and stadium debt and excludes playoff revenue ([Forbes](https://www.forbes.com/sites/justinteitelbaum/2026/03/20/baseballs-most-valuable-teams-2026/)). These are estimates, not audited figures.

| Club | 2025 payroll | Revenue | Payroll share | Operating income | Proposed floor as share of revenue |
|---|---|---|---|---|---|
| Miami | $86.9M | $320M | 27.2% | +$53M | 56.3% |
| Pittsburgh | $108.6M | $330M | 32.9% | +$48M | 54.6% |
| Tampa Bay | $103.4M | $290M | 35.7% | +$31M | 62.1% |
| Athletics | $118.1M | $320M | 36.9% | +$45M | 56.3% |
| Cleveland | $128.2M | $337M | 38.0% | +$53M | 53.5% |
| **St. Louis** | | | **43.9%** (10th lowest) | | **51.5%** |
| MLB overall | | | 49.1% | | |

The league as a whole spent about half its revenue on payroll. The five lowest-spending clubs spent well under 40% and still reported operating profits. The floor would be heavier for some clubs than others: it equals 83.8% of Washington's revenue and 75.4% of the White Sox's, but 21.2% of the Dodgers'. A floor tied to each club's revenue would account for that.

### 10. Deferred salary and contract risk

`sql/analysis/11_deferred_and_long_contract_risk.sql` reads a sourced reference table of 11 notable contracts (`data/reference/notable_contracts.csv`).

Deferred salary moves cash into the future. Luxury-tax payroll counts those deferrals at present value, discounted at the federal mid-term rate ([AP](https://apnews.com/article/ohtani-dodgers-deferred-27aa3212bac2c454d4ef814d7fea0291)). Because the proposed cap and floor are measured on the same luxury-tax payroll, deferrals change how much a club can fit under the cap.

| Player | Club | Contract | Deferred | Share deferred | Paid through | Years paid after last season |
|---|---|---|---|---|---|---|
| Shohei Ohtani | LAD | 10 yrs, $700M | $680M | 97% | 2043 | 10 |
| Mookie Betts | LAD | 12 yrs, $365M | $115M | 32% | 2044 | 12 |
| Freddie Freeman | LAD | 6 yrs, $162M | $57M | 35% | 2040 | 13 |
| Blake Snell | LAD | 5 yrs, $182M | $66M | 36% | — | — |
| Tarik Skubal | NYM | 9 yrs, $450M | $30M | 7% | 2046 | 11 |
| Seiya Suzuki | SD | 5 yrs, $110M | $21M | 19% | 2050 | 19 |
| Stephen Strasburg | WSH | 7 yrs, $245M | $80M | 33% | 2029 | 3 |
| Chris Davis | BAL | 7 yrs, $161M | $42M | 26% | 2037 | 15 |
| Bobby Bonilla | NYM | $5.9M owed in 2000 | $5.9M at 8% | 100% | 2035 | 35 |

- Ohtani's $70M headline average counts about $46M a year toward the luxury tax, 34% less ([AP](https://apnews.com/article/ohtani-dodgers-deferred-27aa3212bac2c454d4ef814d7fea0291)). Snell's deal counts about $31.4M instead of $36.4M ([ESPN](https://www.espn.co.uk/mlb/story/_/id/42815541/mlb-offseason-2024-25-free-agency-los-angeles-dodgers-deferrals-1-billion-snell-ohtani)).
- The Dodgers owe $1.107 billion in deferred pay to 12 players from 2028 to 2047, and MLB's proposal would ban deferred compensation and limit free-agent contracts to five years ([AP](https://apnews.com/article/f824291a93bca89a0cf82e953a67e6ce)). MLB says deferrals would undermine a cap, and players say a ban would hold down salaries ([Sportico](https://www.sportico.com/leagues/baseball/2026/mlb-labor-fight-lockout-future-salary-cap-cba-1234956712/)).
- Deferrals are still spreading as the lockout begins. Tarik Skubal's $450M Mets contract, a record for a pitcher, was finalized a week before the lockout and defers $30M to 2037–2046, for a team that went 74-88 with baseball's second-highest payroll ([AP via CW39](https://cw39.com/sports/ap-sports/ap-tarik-skubal-and-new-york-mets-finalize-450-million-9-year-contract-record-for-a-pitcher/)). Seiya Suzuki's $110M Padres deal defers $5.25M a year from 2028 to 2031 without interest and pays it out each December 1 through 2050, when he will be 56 ([AP](https://apnews.com/article/seiya-suzuki-padres-contract-deferred-c5fd65e1ae1892048237c4f0044ae36f)).
- Bobby Bonilla Day (July 1) shows how long the tail can be. The Mets deferred $5.9M at 8% interest and pay Bonilla $1,193,248.20 every July 1 from 2011 to 2035 ([CBS Sports](https://www.cbssports.com/mlb/news/bobby-bonilla-day-why-the-mets-still-owe-former-mlb-all-star-more-than-1m-per-year-on-july-1/)).

Long guarantees are risky even without deferrals:

- Anthony Rendon (Angels, 7 yrs, $245M) played 257 of 1,032 possible games, about $0.95M per game played. The final $38M was restructured into five payments of $7.6M ([The Athletic](https://www.nytimes.com/athletic/6929813/2025/12/30/anthony-rendon-angels-buyout-mlb/), [NBC Sports](https://www.nbcsports.com/mlb/anthony-rendon/48513/news)).
- Stephen Strasburg (Nationals, 7 yrs, $245M) made 8 starts after signing and retired in 2024. That is about $30.6M per start, and $80M of it is deferred to 2027–2029 ([Boston Globe](https://www.bostonglobe.com/2024/04/06/sports/stephen-strasburg-retirement/), [Seattle Times/AP](https://www.seattletimes.com/sports/mlb/ap-source-strasburg-nats-reach-record-245m-7-year-deal/)).
- Albert Pujols left the Cardinals for a 10-year, $240M Angels deal, and the Angels released him in its final season while still owing the rest of his $30M salary ([AP](https://apnews.com/2721ecd3154d09e17f13ce11ba577b97)).
- Chris Davis retired with more than a year left on his deal, and the Orioles pay deferred money to him through 2037 ([MLB.com](https://www.mlb.com/news/orioles-chris-davis-retires), [FanGraphs](https://blogs.fangraphs.com/the-value-of-deferred-money-in-the-chris-davis-deal/)).

Two of these clubs show up in finding 7: the Angels (−77.4) and the Nationals (−66.8) are among the three clubs that won the fewest games relative to payroll from 2021 to 2026. Washington is also a floor club (+$57.0M). These are examples, not a random sample, so they show the risk exists rather than how often it happens.

What this means for a floor club: inference from the proposal terms, not a published MLB rule. A deferral lowers the luxury-tax value of a contract, so it adds less toward the floor in the contract years. Payments made after a contract ends, such as Washington's Strasburg payments, use cash but do not appear in a luxury-tax payroll at all. A floor club gets the most floor credit per real dollar from shorter, non-deferred deals.


#### Contract outcomes beyond WAR

`sql/analysis/19_contract_outcomes_multi_stat.sql` joins each deal to Baseball-Reference player seasons and prices the WAR at FanGraphs' free-agent market rate for that season ($10.62M per WAR in 2026). 2020 salary and value are prorated at 60/162.

| Player | Seasons | Production | bWAR | Salary paid | Cost per bWAR | Value vs cost |
|---|---|---|---|---|---|---|
| Mookie Betts (LAD) | 6 | OPS+ 132 | 32.7 | $182.5M | $5.6M | +$164.8M |
| Freddie Freeman (LAD) | 5 | OPS+ 144 | 23.7 | $135.0M | $5.7M | +$116.7M |
| Shohei Ohtani (LAD) | 3 | OPS+ 171; 28 starts, ERA+ 204 | 23.1 | $210.0M* | $9.1M* | +$35.3M* |
| Blake Snell (LAD) | 2 | 20 starts, ERA+ 196 | 3.1 | $72.8M | $23.5M | -$39.9M |
| Albert Pujols (LAA) | 10 | OPS+ 108 | 12.6 | $224.9M | $17.8M | -$91.1M |
| Chris Davis (BAL) | 7 | OPS+ 80 | -2.8 | $146.5M | n/a | -$176.3M |
| Anthony Rendon (LAA) | 7 | 257 games, OPS+ 100 | 3.9 | $223.0M | $57.2M | -$181.5M |
| Stephen Strasburg (WSH) | 7 | 8 starts, 31.3 IP, ERA+ 74 | -0.5 | $223.0M | n/a | -$228.3M |

\* Ohtani is priced at his $70M headline average. He is paid about $2M a year in cash during the contract, and his luxury-tax value is about $46M a year, so on either basis his surplus is far larger. OPS+ and ERA+ are park- and league-adjusted, where 100 is average. "Value vs cost" is an estimate, not a profit figure.

The three healthy stars returned more than they cost. The three worst deals lost $176M-$228M of value each, mostly through injury and decline. That is why long guarantees are a risk for any club, and a larger risk for a club near the floor that can absorb fewer mistakes.

#### Injured and retained money

`sql/analysis/17_injured_and_dead_money.sql` uses Spotrac's payroll components. From 2021 to 2025, 24%-31% of league luxury-tax payroll went to injured players or retained salary for players no longer on the roster. In 2023, that share was 73.7% for the Angels and 41.9% for the Cardinals. The 2026 figure (19.7%) is lower partly because Spotrac's end-of-season snapshot lists less retained salary.

#### What a five-year limit would have changed

MLB's cap proposal would limit a free agent who changes teams to five contract years, and a player re-signing with his own club to six ([AP](https://apnews.com/article/mlb-lockout-proposals-ba6e73f6dfbf485817639e446f088991), [CBS Sports](https://www.cbssports.com/mlb/news/mlb-cba-negotiations-timeline-2026/)). Other leagues already limit length. NBA contracts run at most five years with a player's own team and four elsewhere ([NBA CBA 101](https://cms.nba.com/wp-content/uploads/sites/4/2024/11/2024-25-CBA-101.pdf)). The NHL's new agreement cut its limits from eight and seven years to seven and six starting in 2026-27 ([NHL.com](https://www.nhl.com/news/nhl-new-collective-bargaining-agreement-details)).

`sql/analysis/22_contract_length_limit.sql` splits each long contract in the study into years 1-5 and years 6 and later (seasons through 2026, paid at headline AAV):

![Pay and Baseball-Reference WAR after year five of each long contract, through 2026](docs/img/contract_length_limit.png)

| Player | Contract years | bWAR, years 1-5 | Pay, years 1-5 | Seasons after year 5 | bWAR after year 5 | Pay after year 5 |
|---|---|---|---|---|---|---|
| Albert Pujols (LAA) | 10 | 14.9 | $120.0M | 5 | -2.3 | $104.9M |
| Anthony Rendon (LAA) | 7 | 3.9 | $153.0M | 2 | 0.0 | $70.0M |
| Stephen Strasburg (WSH) | 7 | -0.5 | $153.0M | 2 | 0.0 | $70.0M |
| Chris Davis (BAL) | 7 | -2.8 | $100.5M | 2 | 0.0 | $46.0M |
| Mookie Betts (LAD) | 12 | 28.9 | $152.1M | 1 | 3.8 | $30.4M |

- **The limit removes the tail.** At headline average salary, the four failed deals cost $290.9M after year five for -2.3 bWAR combined. Pujols is the clearest case: 14.9 bWAR in years 1-5, then -2.3 over the last five seasons. This fits the general aging pattern: a player past 30 loses about 0.5 WAR a year on average ([FanGraphs Sabermetrics Library](https://library.fangraphs.com/principles/aging-curve/)).
- **It does not remove injury risk.** Rendon, Strasburg and Davis were already failing inside the first five years ($406.5M for 0.6 bWAR combined). A shorter term limits how long a bad deal lasts, not whether it goes bad.
- **It cuts both ways.** Betts was still worth more than his pay in year six, and Ohtani and Freeman have produced 23+ bWAR each so far. A limit ends deals that work as well as deals that fail, and it takes long-term security from players. The union called the proposal part of "a litany of additional restrictions on player rights" ([CBS Sports](https://www.cbssports.com/mlb/news/mlb-cba-negotiations-timeline-2026/)).
- **It interacts with the tax** (inference, not modeled). Long terms and deferrals spread a contract's value and lower its luxury-tax AAV. Ohtani's deal counts about $46M a year, not $70M. Fewer years for the same money means a higher AAV, so the biggest payrolls would reach the tax thresholds sooner.

These are eight hand-picked contracts, not a random sample, and the split assumes a player would have signed the shorter deal at the same AAV. In practice, a shorter deal would likely pay more per year.

### 11. Cardinals deep dive

![Cardinals opening-day payroll relative to the league average, 2006-2026](docs/img/cardinals_payroll_index.png)

From 2006 to 2024, St. Louis's opening-day payroll was never below 0.97x the league average, and it won the 2006 and 2011 World Series in that stretch. It fell to 0.82x in 2025 and 0.57x in 2026, the lowest of the 21 seasons (`sql/analysis/20_cardinals_long_run.sql`).

| Season | CBT payroll | Rank | vs floor-equivalent* | W-L | Result |
|---|---|---|---|---|---|
| 2021 | $198.4M | 9 | +$68.7M | 90-72 | Wild Card Series |
| 2022 | $174.4M | 13 | +$26.3M | 93-69 | Wild Card Series |
| 2023 | $186.5M | 16 | +$20.2M | 71-91 | Missed |
| 2024 | $207.7M | 14 | +$37.8M | 83-79 | Missed |
| 2025 | $153.5M | 19 | −$20.4M | 78-84 | Missed |
| 2026 | $107.2M | 28 | −$73.0M | 77-85 | Missed |

\* Floor-equivalent applies the 2028 floor's share of 2026 league-average payroll (86%) to each season's league average. It is an assumption used to compare years on equal footing.

St. Louis was comfortably above a floor-equivalent payroll every season from 2021 through 2024. The current gap comes from a $100.5M reduction over two seasons, not from a long-term low-payroll model.

### 12. Policy options compared (2026 payroll)

`sql/analysis/18_policy_scenarios.sql` applies each rule to every club's 2026 luxury-tax payroll and assumes full compliance with no other changes. These are static estimates, not predictions of how clubs would behave.

![Highest-to-lowest club payroll ratio under each policy option](docs/img/policy_scenarios.png)

| Scenario | Clubs changed | Added pay | Removed pay | Top/bottom ratio | Payroll Gini |
|---|---|---|---|---|---|
| A. Status quo | 0 | - | - | 5.13x | 0.229 |
| B. MLB proposal: floor $180.2M + cap $258.2M | 20 | +$661.8M | -$507.8M | 1.43x | 0.085 |
| C. Floor only, $180.2M | 12 | +$661.8M | - | 2.40x | 0.142 |
| D. Floor = 50% of each club's revenue | 16 | +$452.0M | - | 3.62x | 0.184 |
| G. Players' counter: $150M floor, no cap | 11 | +$303.3M | - | 2.89x | 0.182 |

For scale, clubs over the tax threshold owed an estimated $489.7M in luxury tax for 2026, about 74% of the $661.8M floor gap. Doubling tax rates would double that bill on a static basis ($979.3M), though in practice clubs would likely spend less to avoid it.

Most of the drop in payroll inequality comes from the floor. A cap is what takes money out of player salaries.

## Both sides of the cap debate

**MLB's case.** The league frames the cap as a fix for payroll disparity and cost certainty. Sportico reports that the eight champions before Milwaukee each had a top-10 payroll ([Sportico](https://www.sportico.com/leagues/baseball/2026/mlb-labor-fight-lockout-future-salary-cap-cba-1234956712/)). This study's data mostly agrees: seven of those eight had a top-10 opening-day payroll, and the exception is Atlanta in 2021 (14th on opening day, 13th by luxury-tax payroll). MLB spokesperson Glen Caplin said the proposal is about "fixing the payroll disparity" ([AP](https://apnews.com/article/f824291a93bca89a0cf82e953a67e6ce)). MLB proposes tying payroll to a 50/50 split of revenue, limiting free-agent deals to five years and 15% of the cap, and banning deferred pay ([Sportico](https://www.sportico.com/leagues/baseball/2026/mlb-labor-fight-lockout-future-salary-cap-cba-1234956712/), [AP](https://apnews.com/article/f824291a93bca89a0cf82e953a67e6ce)). This study supports part of that case: the top payroll quartile won half of the last 20 titles, and spending at the top is the most concentrated since at least 2006.

**The players' case.** The MLBPA sees a cap as a limit on wages. Players have proposed a floor with penalties for clubs below $150M, a $300M luxury-tax threshold in 2027 and a $1.5M minimum salary ([Sportico](https://www.sportico.com/leagues/baseball/2026/mlb-labor-fight-lockout-future-salary-cap-cba-1234956712/)). Players' share of revenue has fallen to about 49%, from 52% in 2015 and 58% in 2004, according to figures cited by [Sportico](https://www.sportico.com/leagues/baseball/2026/mlb-labor-fight-lockout-future-salary-cap-cba-1234956712/). This study's 2025 estimate is similar: 49.1% of Forbes revenue. The study also supports the players' point that low payrolls are often a choice: the five lowest spenders reported operating profits while spending under 40% of revenue. MLBPA interim executive director Bruce Meyer said the sides are "very far apart" ([AP](https://apnews.com/article/f824291a93bca89a0cf82e953a67e6ce)).

## How a cap could hurt the sport

A cap is not free. Hockey and baseball's own history show four costs, and the NHL's current position shows they last.

- **Lost seasons.** The NHL locked out its players for about 10 months in 2004-05 over its push for a salary cap and became the first North American league to cancel an entire season, all 1,230 games and the Stanley Cup playoffs ([CBS News](https://www.cbsnews.com/news/hockey-season-in-deep-freeze/), [Seattle Times](https://www.seattletimes.com/sports/nhl-players-reach-deal/), [Sports Business Journal](https://www.sportsbusinessjournal.com/Journal/Issues/2018/04/30/Labor-and-Agents/Labor-relations/)). The cap did not end the fighting: the NHL locked out again for 119 days in 2012-13, and players' share of hockey revenue was cut from 57% to 50% ([Sports Business Journal](https://www.sportsbusinessjournal.com/Journal/Issues/2018/04/30/Labor-and-Agents/Labor-relations/)). Baseball has already paid this price once. MLB owners' last firm cap proposal, in 1994, led to a 7.5-month strike and the first canceled World Series in 90 years ([AP](https://apnews.com/article/mlb-salary-cap-96cc8ac5ee5328f3d5c904c55d7cc60f)), with 921 games lost across 1994 and 1995 ([EBSCO](https://www.ebsco.com/research-starters/sports-and-leisure/baseball-strike-forces-cancellation-world-series/)).
- **Pay held back through escrow.** A cap tied to a fixed revenue split means players' pay moves with league revenue. NHL players have part of each paycheck held in escrow to keep the 50-50 split. In 2018-19, players lost 9.65% of their salaries that way ([ABC7/ESPN](https://abc7news.com/post/olympics-flat-salary-cap-changes-to-free-agency-biggest-takeaways-of-the-nhls-new-cba/6312021/)). When the pandemic stopped play in 2019-20, players ran up an escrow debt of about $1.5 billion, and the cap stayed flat at $81.5M from 2019 to 2022 while they paid it back ([NHL.com](https://www.nhl.com/news/nhl-salary-cap-will-rise-to-88-million-in-2024-25)). MLB's proposal also uses a 50/50 revenue split. Under that kind of system, a 2020-style shock would be charged to future salaries.
- **Clubs work around it.** NHL clubs used long-term injured reserve to get cap relief during the regular season, then brought those players back for the playoffs, where the cap did not apply. Tampa Bay won the 2021 Stanley Cup about $18M over the cap after Nikita Kucherov missed the regular season and returned for Game 1 of the playoffs ([The Canadian Press](https://www.thecanadianpressnews.ca/sports/nhlers-discuss-long-term-injured-reserve-rules-obviously-a-loophole-in-the-system/article_3a651534-3219-569e-a30f-51d99f330a6c.html)). By 2023-24, 69% of NHL teams used the rule to go over the cap ([AP](https://apnews.com/article/nhl-playoffs-injured-reserve-2b1fcc789ed72d496e10b67446eace76)). MLB's push to ban deferrals is the same problem in advance: under a cap, any rule that lowers a contract's counted value becomes a workaround.
- **Fewer good players kept together.** A hard cap forces clubs to break up winning rosters when stars get raises. Colorado traded Mikko Rantanen in January 2025 because it feared it could not fit his next contract under the cap ([Sportsnet](https://www.sportsnet.ca/nhl/article/where-the-nhl-salary-cap-could-soar-to-in-the-next-three-years/)). A cap also limits how much an owner who wants to reinvest revenue in the team can spend, which is what fans usually ask for (inference).

**The NHL today, 21 seasons in.** The cap has not settled hockey's money questions.

- **Pay still follows the formula, not the market.** The cap began at $39M in 2005 with a $7.8M maximum salary ([AP](https://apnews.com/article/nhl-salary-cap-af1e5c43c0fce2d25562fd58daab0555)). After the flat years it rose to $88M in 2024-25, $95.5M in 2025-26 and $104M in 2026-27, and it is set at $113.5M for 2027-28 ([NHL.com](https://www.nhl.com/news/topic/catching-up-with/nhl-nhlpa-announce-team-payroll-ranges-for-next-3-seasons-through-2027-28)). Escrow has not been withheld for three seasons, but the post-pandemic formula now holds the cap below revenue. Sportsnet estimates an unadjusted 2026-27 cap of about $128M, and players are tracking to receive only about 43% of revenue through their contracts before a year-end top-up ([Sportsnet](https://www.sportsnet.ca/nhl/article/where-the-nhl-salary-cap-could-soar-to-in-the-next-three-years/)).
- **The workarounds needed a second round of rules.** The 2025 agreement, which runs from September 2026 to September 2030, limits LTIR replacements and adds the first playoff cap. ESPN lists title winners that used LTIR space before returning a player for the playoffs: Chicago in 2015, Tampa Bay in 2021, Vegas in 2023 and Florida in 2024 ([ESPN](https://www.espn.com/nhl/story/_/id/45732725/nhl-nhlpa-cba-new-rules-salary-cap-trades-ebugs-84-games)).
- **Hockey added the same limits MLB now proposes.** The same agreement cuts maximum terms to seven years to re-sign and six to sign elsewhere, and it phases out deferred salary ([ESPN](https://www.espn.com/nhl/story/_/id/45732725/nhl-nhlpa-cba-new-rules-salary-cap-trades-ebugs-84-games)). Twenty years of a cap did not make those rules unnecessary.
- **A cap did not produce more different champions.** From 2006 to 2026, the NHL had 13 different Stanley Cup winners in 21 seasons, including Chicago three times in six years and repeat champions in Pittsburgh, Tampa Bay and Florida ([NHL.com](https://www.nhl.com/news/nhl-stanley-cup-champions-winners-complete-list-287705398)). MLB, with no cap, also had 13 different World Series winners in the same 21 seasons (this study's data). This is a simple count, not a causal test, but it does not support a cap as the path to more winners.
- **Labor peace came at a high price.** The current deal gives hockey labor peace through 2030 ([ESPN](https://www.espn.com/nhl/story/_/id/45732725/nhl-nhlpa-cba-new-rules-salary-cap-trades-ebugs-84-games)), but only after a lost season, a second lockout and a 7-point cut in players' revenue share.

This study's data point the same way. A floor alone delivers about three-quarters of the cap-and-floor's reduction in the top-to-bottom payroll ratio, so most of the competitive-balance benefit is available without the costs above.

## Author's view

This section is my opinion, based on the findings above.

I do not necessarily support a salary cap, but the gap in spending is too wide. In 2026, five clubs spent 29% of all payroll, and the highest payroll was more than five times the lowest. The data point to the bottom of the league as the bigger problem: the top quartile gains a lot from spending, while the bottom two quartiles win about the same and several of those clubs spend well under 40% of their revenue.

The NHL's experience shows what a cap can cost: lost seasons, escrow and constant workarounds. That makes a floor the most direct fix. A floor alone delivers about three-quarters of the full cap-and-floor's reduction in the top-to-bottom payroll ratio (5.13x to 2.40x, versus 1.43x) without cutting any player's pay. Other options that address the gap without a hard cap:

- **A revenue-linked floor**, such as 50% of each club's revenue, so the requirement fits each market.
- **Revenue sharing tied to spending.** The 2012-2016 CBA required revenue-sharing recipients to keep a 40-man payroll at least 25% larger than the amount they received ([Cot's CBA history](https://legacy.baseballprospectus.com/compensation/cots/league-info/cba-history/)). Bringing that back is a precedent both sides have already agreed to once.
- **A limit on guaranteed years, as its own rule.** MLB ties its five- and six-year limits to the cap, but a length limit does not need one. The NBA and the NHL both use one, and the NHL just shortened its own. It cuts the dead-money years shown by Pujols, Rendon, Strasburg and Davis, and it raises the luxury-tax AAV of the biggest deals. Players would want something back, such as the earlier free agency for players aged 30 and older that the union proposed and MLB has said it would accept as part of a cap.
- **Higher luxury-tax rates at the top**, with the money directed to the floor. The 2026 tax bill alone would cover most of the floor gap.

## The lockout and minor leaguers

A common view is that the lockout hurts minor league players the most. The details are more specific:

- **Most minor leaguers are not locked out.** Players not on a 40-man roster are covered by a separate minor league agreement that runs through December 1, 2027 and includes a no-strike, no-lockout clause ([Baseball America](https://www.baseballamerica.com/stories/how-to-get-your-baseball-fix-during-the-mlb-lockout/), [CBS Sports](https://www.cbssports.com/mlb/news/mlb-lockout-logistics-cba-negotiations-free-agency-2027-season/)).
- **Minor leaguers on 40-man rosters are hit hardest.** They are locked out with the major leaguers, so they lose access to team facilities, coaches, doctors and rehab staff, even though most earn far less than big-league salaries ([SI](https://www.si.com/fannation/mlb/fastball/news/what-the-mlb-lockout-means-for-minor-leaguers-on-40-man-rosters-alyssa3), [Reds Minor Leagues](https://www.redsminorleagues.com/2026/12/02/what-does-a-lockout-mean-for-minor-league-baseball-in-2027/)). Eight Top-100 prospects were added to 40-man rosters before the lockout and are now cut off ([Yahoo Sports](https://www.yahoo.com/mlb/articles/fan-guide-mlb-lockout-ii-123544437.html)).
- **The pay gap is large.** In 2026, the MLB minimum is $780,000. A 40-man player in the minors on a first contract earns at a $63,600 annual rate, and one on a second contract at $127,100 ([Cot's CBA history](https://legacy.baseballprospectus.com/compensation/cots/league-info/cba-history/)). The first minor league CBA set minimums from $19,800 (Rookie) to $35,800 (Triple-A) ([Hofstra Law Review](https://hofstralawreview.org/wp-content/uploads/2026/02/BB.3.McGuinness.pdf)). MLB's proposal would raise the two 40-man minor league rates to $73,400 and $146,700 ([AP](https://apnews.com/article/f824291a93bca89a0cf82e953a67e6ce)).
- **Player movement is frozen.** The Rule 5 draft was postponed, and MLB sent clubs a memo setting out lockout procedures ([Yahoo Sports](https://sports.yahoo.com/mlb/articles/why-minor-league-baseball-not-170000388.html), [MLB Trade Rumors](https://www.mlbtraderumors.com/2026/10/mlb-sends-memo-to-teams-outlining-lockout-procedures.html)).

## Recommendation

For a club below the floor, using the Cardinals as the example:

1. Plan for the floor as a three-season commitment, not a one-year number. Under the proposal, St. Louis would need about $540.6M of CBT payroll across the three-season window starting in 2028 and at least $162.2M in 2028 itself. Use 2027, before the system starts, to sign players whose AAV carries into 2028–2030 rather than making one large jump in 2028.
2. Spend for efficiency, not just to reach the number. Over 20 seasons, payroll explains about 13% of win variation, and the clubs that beat their payroll most (Milwaukee, Tampa Bay, Cleveland) did it on below-average budgets. Track wins versus payroll expectation and payroll per marginal win as decision KPIs for every commitment.
3. Size the upside honestly. On the historical relationship, $73M of added payroll is associated with about 5 more wins: 5.3 (95% CI 3.7–6.8) on the pooled model and 4.8 (1.6–8.0) when each club is compared with its own average. The 2026 slope alone gives 2.7, with an interval that includes zero (−0.7 to 6.2). That is meaningful but not transformative, and it is correlation, not a guarantee. Pair it with player-development investment, not instead of it.
4. Keep contracts short and simple. Under a floor, non-deferred money counts in full, and short deals limit the risk shown by Rendon, Strasburg, Chris Davis and Pujols. Use one-to-three-year deals with no deferrals to reach the floor, because the floor counts average annual value and short deals add the most to that number with the least long-term risk, and save long guarantees for players whose health and age profile support them.

For the league-level debate: the cap-and-floor would sharply cut payroll inequality (Gini −63%), but a floor alone gets most of the way there without cutting player pay (Gini −38%). On-field parity was already improving from 2021 to 2026 while payroll spread widened, so a floor works more as a spending guarantee than as a parity fix.

## Limitations

- Correlation is not causation. Analysis 13 shows payroll is mostly set before results, but richer clubs may also differ in scouting, development and front-office quality.
- 2006-2026 uses opening-day payroll from Cot's; 2021-2026 uses Spotrac's luxury-tax payroll. They measure different things (Cot's opening day excludes in-season moves and benefits), so results are compared within each source, not mixed.
- Spotrac matches AP's official year-end figures within 3% for 2021-2025. 2026 year-end figures are provisional.
- Single seasons of 30 clubs are noisy: 11 of 21 are not significant on their own. Pooled club-seasons are not independent, which the between-club and within-club models address.
- 2020 is excluded from pooled results because of its 60-game, prorated format.
- Forbes revenue and operating income are estimates. FanGraphs' dollars per WAR is a market average, and bWAR is one of several WAR models.
- The contracts are hand-picked examples, not a random sample. Snell's deferred amount is reported between $60M and $66M; the table uses ESPN's $66M.
- Policy scenarios are static and assume full compliance with no change in club behavior.
- The 2028 floor and cap are proposals in an ongoing negotiation and may change.

## How to run

Requires PostgreSQL 14+ and Python 3 (used to stream JSON into `COPY` and draw charts with matplotlib).

```bash
createdb mlb_cba
PGDATABASE=mlb_cba ./scripts/build.sh          # verify input checksums, rebuild, run checks, write outputs/
PGDATABASE=mlb_cba ./scripts/mutation_test.sh  # prove the checks catch defects
python3 scripts/make_charts.py                 # redraw charts from outputs/
python3 scripts/make_social_card.py            # redraw the link-preview card
```

The GitHub Actions workflow in `.github/workflows/ci.yml` runs the build and mutation tests against a fresh PostgreSQL service on every push, then fails if any committed output differs from the rebuilt one.

## Repository layout

```
data/raw/            source files exactly as retrieved (Cot's, Spotrac, MLB Stats API JSON, Baseball-Reference)
data/reference/      curated reference data (crosswalk, thresholds, proposals, contracts, Forbes, FanGraphs $/WAR)
data/SHA256SUMS      checksums for every input file
sql/00-04_*.sql      schemas, raw tables, staging, core model, marts
sql/tests/           data-quality checks
sql/analysis/        22 analysis queries, one CSV each in outputs/
scripts/             build, mutation-test and chart scripts
outputs/             query results and QA results
docs/                published report (index.html), data dictionary, QA log, charts
```

## License and citation

Code is MIT licensed (see [LICENSE](LICENSE)). Data in `data/` belongs to its original sources and is included for reproducibility only. To cite this study, use [CITATION.cff](CITATION.cff).

Author: Michael Uretzky · [github.com/michaeluretzky](https://github.com/michaeluretzky)
