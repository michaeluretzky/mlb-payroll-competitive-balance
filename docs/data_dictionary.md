# Data dictionary

## core.dim_franchise
| Column | Type | Description |
|---|---|---|
| mlb_team_id | int (PK) | MLB Stats API team ID. Stable across renames and relocations. |
| current_abbreviation | text | Latest MLB abbreviation (for example `ATH`, `CWS`, `AZ`). |
| current_team_name | text | Latest full team name. |
| league_name, division_name | text | Latest league and division. |

## core.dim_season
| Column | Type | Description |
|---|---|---|
| season | int (PK) | Season year, 2006–2026. |
| cbt_threshold_usd | numeric | Competitive balance tax threshold for that season. |
| scheduled_games | int | Regular-season games scheduled (162; 60 in 2020). |
| is_short_season | bool | True for 2020 only. Pooled long-run results exclude these seasons. |
| postseason_clubs | int | Postseason field size: 8 (2006–2011), 10 (2012–2019, 2021), 16 (2020), 12 (2022+). |

## core.fct_team_season_payroll (grain: franchise-season)
| Column | Type | Description |
|---|---|---|
| season, mlb_team_id | int (PK, FK) | Keys to the dimensions. |
| source_team_code | text | Spotrac code as published (`OAK` through 2024, `ATH` from 2025). |
| cbt_payroll_usd | numeric | End-of-season luxury-tax payroll (AAV basis), per Spotrac. This is the basis MLB uses for the proposed cap and floor. |
| est_tax_bill_usd | numeric | Spotrac-estimated CBT bill (0 when under the threshold). |
| cbt_status | text | `Non-Tax`, `1st-Time`, `2nd-Time`, `3+-Time` payor. |
| active_usd, injured_usd, retained_usd, minor_usd | numeric | Listed payroll components. These do not sum to the total because benefits and other CBT items are not itemized. |
| spotrac_wins, spotrac_losses | int | Record shown by Spotrac. Used only to reconcile with MLB. |

## core.fct_team_season_results (grain: franchise-season)
| Column | Type | Description |
|---|---|---|
| wins, losses, games_played | int | Official regular-season record (MLB Stats API). |
| runs_scored, runs_allowed, run_differential | int | Regular-season runs. |
| division_rank, division_champ | int, bool | Final division standing. |
| made_postseason | bool | Played at least one postseason game. |
| postseason_exit | text | Deepest round reached: `Missed`, `Wild Card Series`, `Division Series`, `LCS`, `World Series`. |
| won_world_series | bool | Won four World Series games. |

## mart.team_season (view, grain: franchise-season)
Everything above, plus measures computed within each season:
| Column | Description |
|---|---|
| win_pct | wins / (wins + losses). |
| pythag_win_pct | Pythagorean expected win % from runs (exponent 1.83). |
| payroll_index | Club payroll / league-average payroll that season (1.00 = average). |
| payroll_z | Standard score of payroll within the season. |
| payroll_rank | 1 = highest payroll. |
| payroll_quartile | `ntile(4)`, where 1 = top 8 payrolls and 4 = bottom 7. |
| expected_wins_from_payroll | Fitted wins from that season's payroll-to-wins regression. |
| wins_vs_payroll_expectation | Actual wins minus expected wins (efficiency). |

## mart.cap_floor_exposure (view, grain: proposal x club, latest season)
| Column | Description |
|---|---|
| gap_to_floor_usd | max(floor − payroll, 0). |
| gap_to_single_season_min_usd | max(90% × floor − payroll, 0). |
| excess_over_cap_usd | max(payroll − cap, 0). |
| band_status | `Below floor`, `Inside band`, `Above cap`. |
| pct_raise_needed | Floor gap as a percentage of current payroll. |

## ref.notable_contracts (grain: contract)

Curated examples of deferred salary and long contracts that did not work out. Source file: `data/reference/notable_contracts.csv`.

| Column | Type | Description |
|---|---|---|
| player | text (PK) | Player name |
| club | text | Club that signed the contract (abbreviation) |
| first_season | int | First season covered |
| contract_years | int | Length of the contract in seasons |
| total_usd | numeric | Headline guaranteed value |
| deferred_usd | numeric | Money paid after the season it was earned (0 if none) |
| cbt_aav_usd | numeric | Reported luxury-tax (present-value) average annual value; NULL if not reported |
| deferred_paid_from / deferred_paid_through | int | First and last year of deferred payments |
| category | text | `deferral`, `underperformed` or `both` |
| games_played / games_possible | int | Games (or starts, for pitchers) over the contract, where reported |
| outcome_note | text | Short factual summary |
| source_url, source_url_2 | text | Reporting used for the row |

## core.fct_team_season_payroll_history (grain: franchise-season, 2006–2026)
| Column | Type | Description |
|---|---|---|
| season, mlb_team_id | int (PK, FK) | Keys to the dimensions. |
| opening_day_payroll_usd | numeric | Opening-day payroll per Cot's Baseball Contracts. 2020 is prorated. |
| team_slug | text | Cot's page slug, mapped through the crosswalk. |
| opening_day_rank | int | Cot's published opening-day rank (checked by H02/H04). |
| year_end_40man_payroll_usd | numeric | Cot's year-end 40-man payroll. |
| cbt_40man_payroll_usd, cbt_40man_rank | numeric, int | AP year-end luxury-tax payroll and rank as reported by Cot's, 2012+ (null before 2012). |
| year_end_is_provisional | bool | True for 2026, where year-end values are rounded provisional figures. |
| source_url | text | Cot's page the row came from. |

## mart.team_season_long (grain: franchise-season, 2006–2026)
| Column | Type | Description |
|---|---|---|
| od_payroll_index | numeric | Opening-day payroll / league average that season (1.00 = average). |
| ye_payroll_index, cbt_payroll_index | numeric | Same index on year-end and AP luxury-tax payroll. |
| od_payroll_rank, od_payroll_quartile | int | Rank and quartile within the season, recomputed from dollars. |
| era | text | 2006–2011, 2012–2016, 2017–2019, 2020, 2021–2026. |
| win_pct, pythag_win_pct, run_diff_per_game | numeric | Win percentage, Pythagorean expectation (exponent 1.83), run differential per game. |
| made_postseason, won_world_series, postseason_exit | bool / text | Postseason outcomes. |
| team, is_short_season, scheduled_games, wins, losses | | Carried from the dimensions and results fact. |

## Reference and raw tables added for the extension
| Table | Grain | Description |
|---|---|---|
| raw.cots_payroll | club-season | Cot's figures as published, one row per club page and season. |
| raw.bref_player_seasons / stg.bref_player_seasons | player-season | Baseball-Reference bWAR, OPS+, ERA+, G, PA, GS, IP (staging converts IP thirds, e.g. 31.1 → 31.33). |
| ref.forbes_team_revenue | club | Forbes 2025 revenue, operating income and franchise value (estimates). |
| ref.dollars_per_war | season | FanGraphs free-agent market price per WAR. |
| ref.ap_opening_day_sample | club | AP's 2026 opening-day payroll for four clubs, used by X06. |
