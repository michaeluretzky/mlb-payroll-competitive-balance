-- 16: How concentrated is spending? Opening-day payroll, 2006-2026.
-- top5_share: share of league payroll spent by the five biggest payrolls (equal split = 16.7%).
-- hhi: Herfindahl-Hirschman index of payroll shares x 10,000 (equal split of 30 clubs = 333).
-- top_to_bottom: highest payroll / lowest payroll.
WITH s AS (
    SELECT season, is_short_season, team, opening_day_payroll_usd AS p,
           opening_day_payroll_usd / sum(opening_day_payroll_usd) OVER (PARTITION BY season) AS share,
           row_number() OVER (PARTITION BY season ORDER BY opening_day_payroll_usd DESC) AS rn
    FROM mart.team_season_long
)
SELECT season, is_short_season,
       round(sum(p) / 1e9, 3)                                    AS league_payroll_b,
       round(100 * sum(share) FILTER (WHERE rn <= 5), 1)         AS top5_share_pct,
       round(100 * sum(share) FILTER (WHERE rn > 25), 1)         AS bottom5_share_pct,
       round(10000 * sum(share * share), 0)                      AS hhi,
       round(max(p) / min(p), 2)                                 AS top_to_bottom_ratio,
       round((stddev_pop(p) / avg(p))::numeric, 3)               AS coeff_of_variation,
       max(team) FILTER (WHERE rn = 1)                           AS top_payroll_club
FROM s GROUP BY season, is_short_season
ORDER BY season;
