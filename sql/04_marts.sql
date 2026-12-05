-- 04_marts.sql
-- Analysis-ready marts.

-- One row per franchise-season with payroll and results side by side, plus
-- within-season relative measures (so 2021 and 2026 dollars are comparable).
CREATE VIEW mart.team_season AS
WITH base AS (
    SELECT r.season, r.mlb_team_id, f.current_abbreviation AS team,
           f.current_team_name AS team_name, r.league_name, r.division_name,
           p.cbt_payroll_usd, p.est_tax_bill_usd, ds.cbt_threshold_usd,
           r.wins, r.losses, r.games_played,
           r.wins::numeric / NULLIF(r.wins + r.losses, 0)                      AS win_pct,
           r.runs_scored, r.runs_allowed, r.run_differential,
           -- Pythagorean expectation (exponent 1.83): luck-adjusted win %
           (r.runs_scored ^ 1.83 / (r.runs_scored ^ 1.83 + r.runs_allowed ^ 1.83))::numeric AS pythag_win_pct,
           r.division_rank, r.division_champ, r.made_postseason, r.postseason_exit, r.won_world_series
    FROM core.fct_team_season_results r
    JOIN core.fct_team_season_payroll p USING (season, mlb_team_id)
    JOIN core.dim_franchise          f USING (mlb_team_id)
    JOIN core.dim_season            ds USING (season)
),
season_stats AS (
    SELECT season,
           avg(cbt_payroll_usd)                         AS lg_avg_payroll,
           stddev_samp(cbt_payroll_usd)                 AS lg_sd_payroll,
           regr_slope(wins, cbt_payroll_usd)            AS wins_per_dollar,
           regr_intercept(wins, cbt_payroll_usd)        AS wins_intercept
    FROM base GROUP BY season
)
SELECT b.*,
       b.cbt_payroll_usd / s.lg_avg_payroll                         AS payroll_index,       -- 1.00 = league average
       ((b.cbt_payroll_usd - s.lg_avg_payroll) / s.lg_sd_payroll)::numeric AS payroll_z,
       rank()  OVER (PARTITION BY b.season ORDER BY b.cbt_payroll_usd DESC) AS payroll_rank,
       ntile(4) OVER (PARTITION BY b.season ORDER BY b.cbt_payroll_usd DESC) AS payroll_quartile, -- 1 = highest
       (s.wins_intercept + s.wins_per_dollar * b.cbt_payroll_usd)::numeric AS expected_wins_from_payroll,
       (b.wins - (s.wins_intercept + s.wins_per_dollar * b.cbt_payroll_usd))::numeric AS wins_vs_payroll_expectation
FROM base b
JOIN season_stats s USING (season);

-- Floor/cap exposure for every club under a given proposal, on the latest completed season.
CREATE VIEW mart.cap_floor_exposure AS
WITH latest AS (SELECT max(season) AS season FROM core.fct_team_season_payroll)
SELECT pr.proposal_id,
       ts.season                                          AS payroll_basis_season,
       ts.team, ts.team_name, ts.division_name,
       ts.cbt_payroll_usd,
       ts.wins, ts.made_postseason,
       pr.floor_usd, pr.cap_usd,
       pr.floor_usd * pr.floor_min_single_season_pct      AS floor_single_season_min_usd,
       GREATEST(pr.floor_usd - ts.cbt_payroll_usd, 0)     AS gap_to_floor_usd,
       GREATEST(pr.floor_usd * pr.floor_min_single_season_pct - ts.cbt_payroll_usd, 0) AS gap_to_single_season_min_usd,
       GREATEST(ts.cbt_payroll_usd - pr.cap_usd, 0)       AS excess_over_cap_usd,
       CASE WHEN ts.cbt_payroll_usd < pr.floor_usd THEN 'Below floor'
            WHEN ts.cbt_payroll_usd > pr.cap_usd   THEN 'Above cap'
            ELSE 'Inside band' END                        AS band_status,
       round(100 * GREATEST(pr.floor_usd - ts.cbt_payroll_usd, 0) / ts.cbt_payroll_usd, 1) AS pct_raise_needed
FROM mart.team_season ts
CROSS JOIN ref.cba_proposal pr
JOIN latest l ON l.season = ts.season;
