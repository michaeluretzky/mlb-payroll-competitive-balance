-- 07: St. Louis Cardinals payroll and results, 2021-2026, against a floor-equivalent line.
-- Floor-equivalent: the 2028 floor expressed as a share of 2026 league-average CBT payroll,
-- applied to each season's league average (an assumption to compare years on equal footing).
WITH floor_share AS (
    SELECT p.floor_usd / avg(t.cbt_payroll_usd) AS share
    FROM mart.team_season t CROSS JOIN ref.cba_proposal p
    WHERE t.season = 2026 AND p.proposal_id = 'MLB_2026_11_03'
    GROUP BY p.floor_usd
),
lg AS (SELECT season, avg(cbt_payroll_usd) AS lg_avg FROM mart.team_season GROUP BY season)
SELECT t.season,
       round(t.cbt_payroll_usd / 1e6, 1)                         AS cbt_payroll_m,
       t.payroll_rank,
       round(t.payroll_index, 2)                                 AS payroll_index,
       round(fs.share * lg.lg_avg / 1e6, 1)                      AS floor_equivalent_m,
       round((t.cbt_payroll_usd - fs.share * lg.lg_avg) / 1e6, 1) AS vs_floor_equivalent_m,
       t.wins, t.losses, t.division_rank, t.postseason_exit,
       round(t.wins_vs_payroll_expectation, 1)                   AS wins_vs_expectation,
       round((t.cbt_payroll_usd - lag(t.cbt_payroll_usd) OVER (ORDER BY t.season)) / 1e6, 1) AS yoy_payroll_change_m
FROM mart.team_season t
JOIN lg USING (season)
CROSS JOIN floor_share fs
WHERE t.team = 'STL'
ORDER BY t.season;
