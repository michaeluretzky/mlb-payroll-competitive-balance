-- 20: Cardinals, 2006-2026, on opening-day payroll relative to the league average (1.00 = average).
SELECT season, is_short_season,
       round(opening_day_payroll_usd / 1e6, 1) AS opening_day_payroll_m,
       od_payroll_rank,
       round(od_payroll_index, 2)              AS payroll_index,
       wins, losses, postseason_exit,
       rank() OVER (ORDER BY od_payroll_index) AS lowest_index_rank_in_21_seasons
FROM mart.team_season_long
WHERE team = 'STL'
ORDER BY season;
