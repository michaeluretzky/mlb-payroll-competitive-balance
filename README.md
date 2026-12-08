# MLB Payroll, Competitive Balance, and the Proposed 2028 Salary Floor

A PostgreSQL case study built around the 2026 MLB lockout. The St. Louis Cardinals are my favorite team, and they are one of the 12 clubs MLB says would fall below the proposed floor. That is why they are the case example throughout. The study uses real public payroll and standings data for 2021–2026 (180 club-seasons) to answer four questions:

1. How much does payroll actually buy in wins and postseason access, and how sure can we be?
2. What would MLB's proposed 2028 cap ($258.2M) and floor ($180.2M) mean for each club?
3. How do deferred salary and long guarantees change what a payroll number means?
4. What should a club below the floor, such as the Cardinals, do about it?

The project is laid out like a production analytics workflow: raw data as received, typed staging, a conformed dimensional model, analysis marts, 24 automated data-quality checks, confidence intervals and significance tests on every payroll-wins estimate, mutation tests that prove those checks catch real defects, and a CI build that rebuilds everything from scratch.

![2026 payroll vs wins](docs/img/payroll_vs_wins_2026.png)

## Context

MLB locked out its players at 12:01 a.m. ET on December 2, 2026, after the collective bargaining agreement expired ([MLB.com](https://www.mlb.com/news/mlb-lockout-begins-december-2-2026)). The league's latest proposal would start a hard cap of $258.2M and a floor of $180.2M in 2028, measured on luxury-tax (CBT) payroll using average annual values ([AP](https://apnews.com/article/cedff9da96b0ed9ad3a340e3a012d700)). A club could fall as low as 90% of the floor ($162.18M) in 2028, but must spend the full floor amount across a three-season window ([AP](https://apnews.com/article/cedff9da96b0ed9ad3a340e3a012d700)). MLB says that, based on 2026 end-of-season payrolls, 12 clubs, including the Cardinals, would need to add a combined $636M to reach the floor, and 8 clubs would need to cut a combined $528M to get under the cap ([MLB.com](https://www.mlb.com/news/mlb-increases-cap-and-floor-in-latest-proposal-sets-2028-target)).

## Executive summary

- Payroll matters, but less than the debate suggests. Across 2021–2026, relative payroll explains about 20% of the variation in win percentage (r = 0.44, 95% CI 0.32–0.55). In 2026 alone, payroll explained 9% of the variation in wins (r = 0.30), and that single-season result is not statistically significant. Neither is 2023.
- The payroll advantage sits at the very top. Top-quartile payrolls averaged 89.5 wins and made the postseason 69% of the time. The third and fourth quartiles were almost identical: 76.4 and 76.5 wins.
- On-field parity improved while payroll spread widened. The Noll-Scully ratio (spread of win percentage, where lower means more parity) fell from 2.24 in 2021 to 1.70 in 2026. Over the same period, the gap between the highest and lowest payroll grew from 4.6x to 5.1x. In 2026, the Brewers won the World Series with the 19th-highest payroll.
- The floor would hit the league's most efficient operators. Milwaukee, Tampa Bay, and Cleveland won between 67.5 and 96.5 more games over six seasons than their payroll predicted. All three sit below the floor, and Cleveland would need to nearly double its payroll (+98%).
- The Cardinals' gap was built quickly. St. Louis cut payroll from $207.7M (14th) in 2024 to $107.2M (28th) in 2026. It now faces the third-largest gap in baseball: +$73.0M (+68%) to reach the floor, or +$55.0M to reach the 2028 single-season minimum.
- Headline contract values overstate what counts. Luxury-tax payroll counts deferred money at present value, so Shohei Ohtani's $700M deal counts about $46M a year, not $70M. Long guarantees also carry injury and decline risk: the Angels paid Anthony Rendon $245M for 257 of 1,032 possible games.
- The band would compress payroll sharply. Under full compliance, the top-to-bottom payroll ratio would fall from 5.13x to 1.43x and the payroll Gini coefficient from 0.229 to 0.085.

## Data sources

| Source | What it provides | Grain | Retrieved |
|---|---|---|---|
| [Spotrac MLB Tax Tracker](https://www.spotrac.com/mlb/tax/_/year/2026) (2021–2026 pages) | CBT payroll, tax status, estimated tax bill, payroll components, CBT threshold | Club-season | 2026-12-05 |
| [MLB Stats API](https://statsapi.mlb.com/api/v1/standings?leagueId=103,104&season=2026&standingsTypes=regularSeason) – standings | Wins, losses, runs, division rank, division title | Club-season | 2026-12-05 |
| MLB Stats API – postseason schedule | Every postseason game and winner (used to find round reached and the champion) | Game | 2026-12-05 |
| Contract reporting from [AP](https://apnews.com/article/ohtani-dodgers-deferred-27aa3212bac2c454d4ef814d7fea0291), [ESPN](https://www.espn.co.uk/mlb/story/_/id/42815541/mlb-offseason-2024-25-free-agency-los-angeles-dodgers-deferrals-1-billion-snell-ohtani), [FanGraphs](https://blogs.fangraphs.com/the-value-of-deferred-money-in-the-chris-davis-deal/) and others (one source URL per row) | Deferred amounts, payout windows, luxury-tax values and outcomes for 11 notable contracts | Contract | 2026-12-08 |
| [MLB.com proposal coverage](https://www.mlb.com/news/mlb-increases-cap-and-floor-in-latest-proposal-sets-2028-target) and [fact sheet](https://www.mlb.com/level-the-playing-field/fact-sheets/transition-proposal) | Cap, floor, affected club lists, MLB's reported dollar totals | Proposal | 2026-12-05 |

Raw files are committed unchanged in `data/raw/`. Curated reference data, such as the team-code crosswalk, proposal terms and the notable-contracts table, is in `data/reference/`.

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
| `ref` | Curated reference data | team-code crosswalk, CBT thresholds, proposals, MLB-reported impacts, notable contracts |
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

`sql/tests/data_quality_checks.sql` runs 24 checks after every build. Any failed `error` check stops the build.

| Group | Examples |
|---|---|
| Completeness and grain | 30 clubs per season; every source code maps to exactly one franchise; no rows lost between layers; no join fan-out in marts; mart totals tie back to core |
| Validity | Payroll within a plausible band; tax status consistent with payroll versus threshold; tax bill only for clubs over the threshold |
| Internal consistency | League wins = league losses; run differential nets to zero; exactly one champion; postseason field of 10 (2021) or 12 (2022+) |
| Cross-source reconciliation | Spotrac W-L record matches the official MLB record for all 180 club-seasons; modeled floor and cap club lists match MLB's published lists exactly |
| Continuity | The Athletics' relocation keeps one continuous franchise |
| Contract reference | Deferred and luxury-tax values never exceed the headline value; payout dates are complete and in order; every row has a source URL |

Current result: 23 checks pass, and 1 warning is documented. Six club-seasons finished short of 162 games because of unplayed rainouts, which is not data loss.

`scripts/mutation_test.sh` injects nine known defects, such as a dropped row, a wrong win total, an overlapping code mapping, a payroll typo, or a deferral larger than its contract, and confirms the expected checks fail each time. All nine are caught.

### Reconciliation to MLB's numbers

| Side | MLB clubs | Modeled clubs | MLB total | Modeled total | Variance |
|---|---|---|---|---|---|
| Floor | 12 | 12 | $636.0M | $661.8M | +4.1% |
| Cap | 8 | 8 | $528.0M | $507.8M | −3.8% |

The club lists match exactly, but the dollar totals differ by about 4%. A single uniform adjustment of roughly $2.2–2.5M per club would close both gaps. That adjustment would also push Atlanta ($257.5M) over the cap, though, and MLB does not list Atlanta. So the differences are club-specific, likely from timing or AAV calculation differences between Spotrac's estimates and MLB's official CBT figures, not a systematic offset. All club-level numbers below use Spotrac's figures. Treat them as accurate to within a few million dollars per club. See [docs/qa_log.md](docs/qa_log.md).

## Findings

### 1. Payroll buys wins, weakly and unevenly

| Season | r (95% CI) | R² | Wins per $10M (95% CI) | Significant at 5%? |
|---|---|---|---|---|
| 2021 | 0.50 (0.17 to 0.73) | 0.25 | 1.31 (0.44 to 2.18) | Yes |
| 2022 | 0.63 (0.35 to 0.81) | 0.40 | 1.50 (0.79 to 2.21) | Yes |
| 2023 | 0.22 (−0.16 to 0.54) | 0.05 | 0.40 (−0.30 to 1.11) | No |
| 2024 | 0.47 (0.13 to 0.71) | 0.22 | 0.80 (0.21 to 1.38) | Yes |
| 2025 | 0.54 (0.23 to 0.76) | 0.30 | 0.78 (0.32 to 1.25) | Yes |
| 2026 | 0.30 (−0.07 to 0.59) | 0.09 | 0.38 (−0.09 to 0.84) | No |
| Pooled (relative payroll, n = 180) | 0.44 (0.32 to 0.55) | 0.20 | 1.51 per +10% of league average (1.06 to 1.96) | Yes |

### Statistical reliability

`sql/analysis/10_statistical_reliability.sql` adds Fisher-z confidence intervals for each correlation, t-tests, and 95% intervals for each slope. It also turns each slope into the expected wins from closing the Cardinals' $73M gap.

| Model | n | r (95% CI) | Wins from +$73M (95% CI) |
|---|---|---|---|
| 2026 season only | 30 | 0.30 (−0.07 to 0.59) | 2.7 (−0.7 to 6.2) |
| Pooled club-seasons | 180 | 0.44 (0.32 to 0.55) | 5.3 (3.7 to 6.8) |
| Between clubs (six-season averages) | 30 | 0.57 (0.26 to 0.77) | 5.4 (2.4 to 8.4) |
| Within clubs (each club vs its own average) | 180 (df 149) | 0.23 (0.09 to 0.37) | 4.8 (1.6 to 8.0) |

The pooled rows are not independent, since each club appears six times. The between-club and within-club models address that. Both stay positive and significant. The within-club model is the most useful for a single club's decision: when a club spends more than its own norm, it wins more, though by less than the cross-club comparison suggests. Single seasons of 30 clubs are too noisy to rely on alone.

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

### 6. Deferred salary and contract risk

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

Two of these clubs show up in finding 5: the Angels (−77.4) and the Nationals (−66.8) are among the three clubs that won the fewest games relative to payroll from 2021 to 2026. Washington is also a floor club (+$57.0M). These are examples, not a random sample, so they show the risk exists rather than how often it happens.

What this means for a floor club: inference from the proposal terms, not a published MLB rule. A deferral lowers the luxury-tax value of a contract, so it adds less toward the floor in the contract years. Payments made after a contract ends, such as Washington's Strasburg payments, use cash but do not appear in a luxury-tax payroll at all. A floor club gets the most floor credit per real dollar from shorter, non-deferred deals.

### 7. Cardinals deep dive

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
3. Size the upside honestly. On the historical relationship, $73M of added payroll is associated with about 5 more wins: 5.3 (95% CI 3.7–6.8) on the pooled model and 4.8 (1.6–8.0) when each club is compared with its own average. The 2026 slope alone gives 2.7, with an interval that includes zero (−0.7 to 6.2). That is meaningful but not transformative, and it is correlation, not a guarantee. Pair it with player-development investment, not instead of it.
4. Keep contracts short and simple. Under a floor, non-deferred money counts in full, and short deals limit the risk shown by Rendon, Strasburg and Pujols. Use one-to-three-year deals and front-loaded salaries to reach the floor, and save long guarantees for players whose health and age profile support them.

For the league-level debate: the band would sharply cut payroll inequality (Gini −63%), but the data show on-field parity was already improving while payroll spread widened. A floor works more as a spending guarantee than as a parity fix.

## Limitations

- Payrolls are Spotrac's CBT estimates, not MLB's official figures. They reconcile to MLB's published totals within about 4%.
- Six seasons is a small sample. Correlations vary widely by year (0.22–0.63), and the 2023 and 2026 single-season results are not statistically significant.
- Pooled club-seasons are not independent. The between-club and within-club models address this, and both remain significant.
- All relationships are correlational. Payroll and wins influence each other, since winning clubs add salary at the deadline and losing clubs shed it. The within-club model does not remove this reverse causality.
- The notable-contracts table is a hand-picked set of examples with one or two sources per row, not a complete list of deferred or underperforming deals. Snell's deferred amount is reported between $60M and $66M; the table uses ESPN's $66M.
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
data/reference/      curated reference data (crosswalk, thresholds, proposal terms, notable contracts)
sql/00-04_*.sql      schemas, raw tables, staging, core model, marts
sql/tests/           data-quality checks
sql/analysis/        eleven analysis queries, one CSV each in outputs/
scripts/             build and mutation-test runners
outputs/             query results and QA results
docs/                data dictionary, QA log, charts
```

Author: Michael Uretzky · [github.com/michaeluretzky](https://github.com/michaeluretzky)
