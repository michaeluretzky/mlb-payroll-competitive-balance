-- 02: Outcomes by within-season payroll quartile (1 = top 8 payrolls, 4 = bottom 7).
SELECT payroll_quartile,
       count(*)                                                        AS team_seasons,
       round(avg(cbt_payroll_usd) / 1e6, 1)                            AS avg_payroll_m,
       round(avg(wins), 1)                                             AS avg_wins,
       round(100.0 * avg(made_postseason::int), 1)                     AS postseason_rate_pct,
       count(*) FILTER (WHERE postseason_exit IN ('LCS', 'World Series')) AS lcs_appearances,
       count(*) FILTER (WHERE won_world_series)                        AS titles,
       count(*) FILTER (WHERE wins >= 90)                              AS seasons_90_plus_wins,
       count(*) FILTER (WHERE wins < 70)                               AS seasons_under_70_wins
FROM mart.team_season
GROUP BY payroll_quartile
ORDER BY payroll_quartile;
