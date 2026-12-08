-- 17: Money paid to players who are not helping the current roster. Spotrac luxury-tax payroll split:
-- injured (on the injured list at the snapshot) and retained (salary paid to players a club released
-- or traded away, often called dead money). Seasons 2021-2026.
WITH c AS (
    SELECT season, team, t.cbt_payroll_usd AS total,
           p.injured_usd, p.retained_usd
    FROM mart.team_season t
    JOIN core.fct_team_season_payroll p USING (season, mlb_team_id)
)
SELECT season,
       round(sum(injured_usd) / 1e6, 1)                                           AS injured_m,
       round(sum(retained_usd) / 1e6, 1)                                          AS retained_m,
       round(100 * sum(injured_usd + retained_usd) / sum(total), 1)               AS league_injured_plus_retained_pct,
       (array_agg(team ORDER BY (injured_usd + retained_usd) / total DESC))[1]    AS highest_share_club,
       round(100 * max((injured_usd + retained_usd) / total), 1)                  AS highest_share_pct,
       round(100 * max((injured_usd + retained_usd) / total) FILTER (WHERE team = 'STL'), 1) AS stl_share_pct
FROM c GROUP BY season ORDER BY season;
