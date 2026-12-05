-- 01: How strongly does payroll track wins? Per season, plus a pooled view on relative payroll.
SELECT * FROM (
SELECT season::text                                            AS season,
       count(*)                                                AS clubs,
       round(corr(cbt_payroll_usd, wins)::numeric, 3)          AS corr_payroll_wins,
       round(regr_r2(wins, cbt_payroll_usd)::numeric, 3)       AS r_squared,
       round((regr_slope(wins, cbt_payroll_usd) * 1e7)::numeric, 2) AS wins_per_10m_payroll,
       round(corr(payroll_index, pythag_win_pct)::numeric, 3)  AS corr_payroll_pythag
FROM mart.team_season
GROUP BY season
UNION ALL
SELECT '2021-2026 pooled (payroll index)', count(*),
       round(corr(payroll_index, win_pct)::numeric, 3),
       round(regr_r2(win_pct, payroll_index)::numeric, 3),
       -- wins per +0.10 of league-average payroll, scaled to 162 games
       round((regr_slope(win_pct, payroll_index) * 0.10 * 162)::numeric, 2),
       round(corr(payroll_index, pythag_win_pct)::numeric, 3)
FROM mart.team_season
) x
ORDER BY length(season), season;
