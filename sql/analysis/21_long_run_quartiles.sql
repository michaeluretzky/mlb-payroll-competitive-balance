-- 21: Outcomes by opening-day payroll quartile within each season, 2006-2026 excluding 2020 (600 club-seasons).
-- Quartile 1 = the 7-8 highest payrolls that season. Wins are scaled to 162 games.
SELECT od_payroll_quartile                                   AS payroll_quartile,
       count(*)                                              AS club_seasons,
       round(avg(wins * 162.0 / (wins + losses)), 1)         AS avg_wins_per_162,
       round(100 * avg(made_postseason::int), 1)             AS postseason_rate_pct,
       sum(won_world_series::int)                            AS titles,
       round(100.0 * sum(won_world_series::int) / 20, 0)     AS share_of_20_titles_pct
FROM mart.team_season_long
WHERE NOT is_short_season
GROUP BY 1 ORDER BY 1;
