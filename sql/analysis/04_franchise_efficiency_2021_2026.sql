-- 04: Six-season franchise scorecard. "Wins vs payroll expectation" uses each season's own
-- payroll->wins regression, so it measures how much a club beat (or missed) what its spend predicts.
-- $ per marginal win uses the common replacement-level convention of ~48 wins (a .294 team).
SELECT team,
       team_name,
       round(sum(cbt_payroll_usd) / 1e6, 0)                               AS payroll_6yr_m,
       round(avg(payroll_index), 2)                                       AS avg_payroll_index,
       sum(wins)                                                          AS wins_6yr,
       round(sum(wins_vs_payroll_expectation), 1)                         AS wins_vs_expectation_6yr,
       count(*) FILTER (WHERE made_postseason)                            AS postseason_apps,
       count(*) FILTER (WHERE won_world_series)                           AS titles,
       round(sum(cbt_payroll_usd) / NULLIF(sum(wins - 48), 0) / 1e6, 2)   AS payroll_per_marginal_win_m,
       rank() OVER (ORDER BY sum(wins_vs_payroll_expectation) DESC)       AS efficiency_rank
FROM mart.team_season
GROUP BY team, team_name
ORDER BY efficiency_rank;
