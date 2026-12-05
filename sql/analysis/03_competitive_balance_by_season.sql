-- 03: Competitive-balance and payroll-dispersion metrics by season.
-- Noll-Scully = actual SD of win% / SD expected if every game were a coin flip (0.5/sqrt(162)). 1.0 = perfect parity.
-- Payroll Gini computed from all pairwise absolute differences.
WITH gini AS (
    SELECT a.season,
           sum(abs(a.cbt_payroll_usd - b.cbt_payroll_usd)) / (2 * count(*) * avg(a.cbt_payroll_usd)) AS payroll_gini
    FROM mart.team_season a
    JOIN mart.team_season b USING (season)
    GROUP BY a.season
)
SELECT t.season,
       round((stddev_pop(t.win_pct) / (0.5 / sqrt(162)))::numeric, 2)          AS noll_scully,
       round(g.payroll_gini::numeric, 3)                                       AS payroll_gini,
       round(max(t.cbt_payroll_usd) / min(t.cbt_payroll_usd), 2)               AS top_to_bottom_payroll_ratio,
       round(max(t.cbt_payroll_usd) / 1e6, 1)                                  AS max_payroll_m,
       round(min(t.cbt_payroll_usd) / 1e6, 1)                                  AS min_payroll_m,
       max(t.team) FILTER (WHERE t.won_world_series)                           AS champion,
       max(t.payroll_rank) FILTER (WHERE t.won_world_series)                   AS champion_payroll_rank,
       count(*) FILTER (WHERE t.made_postseason AND t.payroll_quartile = 4)    AS bottom_quartile_postseason_clubs
FROM mart.team_season t
JOIN gini g USING (season)
GROUP BY t.season, g.payroll_gini
ORDER BY t.season;
