# MLB Payroll, Competitive Balance, and the Proposed 2028 Salary Floor

A PostgreSQL case study built around the 2026 MLB lockout. It uses real public payroll and standings data for 2021–2026 (180 club-seasons) to answer three questions:

1. How much does payroll actually buy in wins and postseason access?
2. What would MLB's proposed 2028 cap ($258.2M) and floor ($180.2M) mean for each club?
3. What should a club below the floor, such as the St. Louis Cardinals, do about it?

The project is laid out like a production analytics workflow: raw data as received, typed staging, a conformed dimensional model, analysis marts, 22 automated data-quality checks, mutation tests that prove those checks catch real defects, and a CI build that rebuilds everything from scratch.

![2026 payroll vs wins](docs/img/payroll_vs_wins_2026.png)

## Context

MLB locked out its players at 12:01 a.m. ET on December 2, 2026, after the collective bargaining agreement expired ([MLB.com](https://www.mlb.com/news/mlb-lockout-begins-december-2-2026)). The league's latest proposal would start a hard cap of $258.2M and a floor of $180.2M in 2028, measured on luxury-tax (CBT) payroll using average annual values ([AP](https://apnews.com/article/cedff9da96b0ed9ad3a340e3a012d700)). A club could fall as low as 90% of the floor ($162.18M) in 2028, but must spend the full floor amount across a three-season window ([AP](https://apnews.com/article/cedff9da96b0ed9ad3a340e3a012d700)). MLB says that, based on 2026 end-of-season payrolls, 12 clubs, including the Cardinals, would need to add a combined $636M to reach the floor, and 8 clubs would need to cut a combined $528M to get under the cap ([MLB.com](https://www.mlb.com/news/mlb-increases-cap-and-floor-in-latest-proposal-sets-2028-target)).

## Executive summary

- Payroll matters, but less than the debate suggests. Across 2021–2026, relative payroll explains about 20% of the variation in win percentage (r = 0.44). In 2026 alone, payroll explained 9% of the variation in wins (r = 0.30).
- The payroll advantage sits at the very top. Top-quartile payrolls averaged 89.5 wins and made the postseason 69% of the time. The third and fourth quartiles were almost identical: 76.4 and 76.5 wins.
- On-field parity improved while payroll spread widened. The Noll-Scully ratio (spread of win percentage, where lower means more parity) fell from 2.24 in 2021 to 1.70 in 2026. Over the same period, the gap between the highest and lowest payroll grew from 4.6x to 5.1x. In 2026, the Brewers won the World Series with the 19th-highest payroll.
- The floor would hit the league's most efficient operators. Milwaukee, Tampa Bay, and Cleveland won between 67.5 and 96.5 more games over six seasons than their payroll predicted. All three sit below the floor, and Cleveland would need to nearly double its payroll (+98%).
- The Cardinals' gap was built quickly. St. Louis cut payroll from $207.7M (14th) in 2024 to $107.2M (28th) in 2026. It now faces the third-largest gap in baseball: +$73.0M (+68%) to reach the floor, or +$55.0M to reach the 2028 single-season minimum.
- The band would compress payroll sharply. Under full compliance, the top-to-bottom payroll ratio would fall from 5.13x to 1.43x and the payroll Gini coefficient from 0.229 to 0.085.

## Data sources

| Source | What it provides | Grain | Retrieved |
|---|---|---|---|
| [Spotrac MLB Tax Tracker](https://www.spotrac.com/mlb/tax/_/year/2026) (2021–2026 pages) | CBT payroll, tax status, estimated tax bill, payroll components, CBT threshold | Club-season | 2026-12-05 |
| [MLB Stats API](https://statsapi.mlb.com/api/v1/standings?leagueId=103,104&season=2026&standingsTypes=regularSeason) – standings | Wins, losses, runs, division rank, division title | Club-season | 2026-12-05 |
| MLB Stats API – postseason schedule | Every postseason game and winner (used to find round reached and the champion) | Game | 2026-12-05 |
| [MLB.com proposal coverage](https://www.mlb.com/news/mlb-increases-cap-and-floor-in-latest-proposal-sets-2028-target) and [fact sheet](https://www.mlb.com/level-the-playing-field/fact-sheets/transition-proposal) | Cap, floor, affected club lists, MLB's reported dollar totals | Proposal | 2026-12-05 |

Raw files are committed unchanged in `data/raw/`. Curated reference data, such as the team-code crosswalk and proposal terms, is in `data/reference/`.

## Data model

```mermaid
erDiagram
    dim_franchise ||--o{ fct_team_season_payroll : "mlb_team_id"
    dim_franchise ||--o{ fct_team_season_results : "mlb_team_id"
    dim_season    ||--o{ fct_team_season_payroll : "season"
    dim_season    ||--o{ fct_team_season_results : "season"
    team_code_crosswalk }o--|| dim_franchise : "maps source codes"
    cba_proposal  ||--o{ mlb_reported_impact : "proposal_id"
    cba_proposal  ||--o{ mlb_reported_clubs : "proposal_id"

    dim_franchise { int mlb_team_id PK  text current_abbreviation  text league_name  text division_name }
    dim_season { int season PK  numeric cbt_threshold_usd  int scheduled_games }
    fct_team_season_payroll { int season PK  int mlb_team_id PK  numeric cbt_payroll_usd  numeric est_tax_bill_usd  text cbt_status }
    fct_team_season_results { int season PK  int mlb_team_id PK  int wins  int losses  int run_differential  bool made_postseason  bool won_world_series }
    cba_proposal { text proposal_id PK  int effective_season  numeric cap_usd  numeric floor_usd }
```

| Schema | Purpose | Objects |
|---|---|---|
| `raw` | Source payloads exactly as received | `spotrac_cbt_lines` (one row per source line), `mlb_api_docs` (JSONB) |
| `ref` | Curated reference data | team-code crosswalk, CBT thresholds, proposals, MLB-reported impacts |
| `stg` | Parsed and typed, one view per source grain | `spotrac_cbt_payroll`, `mlb_standings`, `mlb_postseason_team_games` |
| `core` | Conformed star schema with enforced PK/FK/CHECK constraints | 2 dimensions, 2 facts |
| `mart` | Analysis-ready views | `team_season`, `cap_floor_exposure` |
| `qa` | Test results | `check_results` |

Design choices worth noting:

- Franchises are keyed on MLB's stable team ID, not the abbreviation. Oakland (`OAK`, 2021–2024) and the Athletics (`ATH`, 2025–2026) stay one franchise through a crosswalk with effective dates.
- The Spotrac parser looks up columns by header name, not by position. The 2026 page added a "Space" column, which would have silently shifted every positional field.
- JSON is parsed in SQL with `jsonb_array_elements` and `jsonb_each`. Postseason games are deduplicated on `gamePk` because suspended games can appear twice in the schedule.
- Win and payroll measures are computed within each season (payroll index, z-score, quartile, wins versus payroll expectation), so 2021 and 2026 dollars can be compared fairly.

Full column definitions are in [docs/data_dictionary.md](docs/data_dictionary.md).

## Data quality

`sql/tests/data_quality_checks.sql` runs 22 checks after every build. Any failed `error` check stops the build.

| Group | Examples |
|---|---|
| Completeness and grain | 30 clubs per season; every source code maps to exactly one franchise; no rows lost between layers; no join fan-out in marts; mart totals tie back to core |
| Validity | Payroll within a plausible band; tax status consistent with payroll versus threshold; tax bill only for clubs over the threshold |
| Internal consistency | League wins = league losses; run differential nets to zero; exactly one champion; postseason field of 10 (2021) or 12 (2022+) |
| Cross-source reconciliation | Spotrac W-L record matches the official MLB record for all 180 club-seasons; modeled floor and cap club lists match MLB's published lists exactly |
| Continuity | The Athletics' relocation keeps one continuous franchise |

Current result: 21 checks pass, and 1 warning is documented. Six club-seasons finished short of 162 games because of unplayed rainouts, which is not data loss.

`scripts/mutation_test.sh` injects seven known defects, such as a dropped row, a wrong win total, an overlapping code mapping, or a payroll typo, and confirms the expected checks fail each time. All seven are caught.

### Reconciliation to MLB's numbers

| Side | MLB clubs | Modeled clubs | MLB total | Modeled total | Variance |
|---|---|---|---|---|---|
| Floor | 12 | 12 | $636.0M | $661.8M | +4.1% |
| Cap | 8 | 8 | $528.0M | $507.8M | −3.8% |

The club lists match exactly, but the dollar totals differ by about 4%. A single uniform adjustment of roughly $2.2–2.5M per club would close both gaps. That adjustment would also push Atlanta ($257.5M) over the cap, though, and MLB does not list Atlanta. So the differences are club-specific, likely from timing or AAV calculation differences between Spotrac's estimates and MLB's official CBT figures, not a systematic offset. All club-level numbers below use Spotrac's figures. Treat them as accurate to within a few million dollars per club. See [docs/qa_log.md](docs/qa_log.md).

## Findings

### 1. Payroll buys wins, weakly and unevenly

| Season | r (payroll, wins) | R² | Wins per $10M |
|---|---|---|---|
| 2021 | 0.50 | 0.25 | 1.31 |
| 2022 | 0.63 | 0.40 | 1.50 |
| 2023 | 0.22 | 0.05 | 0.40 |
| 2024 | 0.47 | 0.22 | 0.80 |
| 2025 | 0.54 | 0.30 | 0.78 |
| 2026 | 0.30 | 0.09 | 0.38 |
| Pooled (relative payroll) | 0.44 | 0.20 | 1.51 per +10% of league average |

### 2. The edge is concentrated in the top quartile

| Payroll quartile | Avg payroll | Avg wins | Postseason rate | Titles | <70-win seasons |
|---|---|---|---|---|---|
| 1 (top 8) | $278.0M | 89.5 | 68.8% | 3 | 0 |
| 2 | $205.5M | 80.4 | 29.2% | 2 | 7 |
| 3 | $147.6M | 76.4 | 31.0% | 1 | 12 |
| 4 (bottom 7) | $103.3M | 76.5 | 23.8% | 0 | 13 |

Below the top quartile, more payroll barely moves average wins. Lower payroll does sharply raise the risk of a very bad season.

### 3. Parity improved as payroll inequality grew

![Parity vs payroll spread](docs/img/balance_vs_payroll_spread.png)

| Season | Noll-Scully | Payroll Gini | Top/bottom ratio | Champion (payroll rank) |
|---|---|---|---|---|
| 2021 | 2.24 | 0.205 | 4.62 | ATL (13) |
| 2022 | 2.27 | 0.200 | 4.59 | HOU (9) |
| 2023 | 2.03 | 0.202 | 4.58 | TEX (8) |
| 2024 | 1.93 | 0.206 | 4.21 | LAD (1) |
| 2025 | 1.81 | 0.221 | 4.80 | LAD (1) |
| 2026 | 1.70 | 0.229 | 5.13 | MIL (19) |

### 4. What the floor means for each club (2026 CBT payroll basis)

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

### 5. Efficiency: who gets the most from each dollar (2021–2026)

Wins versus payroll expectation compares each club's wins with what its payroll predicts in that season's regression. Top three: Milwaukee +96.5, Tampa Bay +90.1, Cleveland +67.5. Bottom three: Colorado −109.5, Los Angeles Angels −77.4, Washington −66.8. St. Louis is 12th at +6.6, and its 2026 club won almost exactly what its payroll predicted (−0.1).

### 6. Cardinals deep dive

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

## Recommendation

For a club below the floor, using the Cardinals as the example:

1. Plan for the floor as a three-season commitment, not a one-year number. Under the proposal, St. Louis would need about $540.6M of CBT payroll across the three-season window starting in 2028 and at least $162.2M in 2028 itself. Use 2027, before the system starts, to sign players whose AAV carries into 2028–2030 rather than making one large jump in 2028.
2. Spend for efficiency, not just to reach the number. Payroll explains only about a fifth of win variation, and the clubs that beat their payroll most (Milwaukee, Tampa Bay, Cleveland) did it on below-average budgets. Track wins versus payroll expectation and payroll per marginal win as decision KPIs for every commitment.
3. Size the upside honestly. On the historical relationship, $73M of added payroll is associated with roughly 3–5 more wins (2.8 using the 2026 slope, 5.3 using the pooled slope). That is meaningful but not transformative, and it is correlation, not a guarantee. Pair it with player-development investment, not instead of it.

For the league-level debate: the band would sharply cut payroll inequality (Gini −63%), but the data show on-field parity was already improving while payroll spread widened. A floor works more as a spending guarantee than as a parity fix.

## Limitations

- Payrolls are Spotrac's CBT estimates, not MLB's official figures. They reconcile to MLB's published totals within about 4%.
- Six seasons is a small sample. Correlations vary widely by year (0.22–0.63).
- All relationships are correlational. Payroll and wins influence each other, since winning clubs add salary at the deadline and losing clubs shed it.
- The 2028 floor and cap are proposals in an ongoing negotiation and may change.

## How to run

Requires PostgreSQL 14+ and Python 3 (used only to stream JSON files into `COPY`).

```bash
createdb mlb_cba
PGDATABASE=mlb_cba ./scripts/build.sh          # rebuild, run checks, write outputs/
PGDATABASE=mlb_cba ./scripts/mutation_test.sh  # prove the checks catch defects
```

The GitHub Actions workflow in `.github/workflows/ci.yml` runs both scripts against a fresh PostgreSQL service on every push.

## Repository layout

```
data/raw/            source files exactly as retrieved (Spotrac extracts, MLB Stats API JSON)
data/reference/      curated reference data (crosswalk, thresholds, proposal terms)
sql/00-04_*.sql      schemas, raw tables, staging, core model, marts
sql/tests/           data-quality checks
sql/analysis/        nine analysis queries, one CSV each in outputs/
scripts/             build and mutation-test runners
outputs/             query results and QA results
docs/                data dictionary, QA log, charts
```

Author: Michael Uretzky · [github.com/michaeluretzky](https://github.com/michaeluretzky)
