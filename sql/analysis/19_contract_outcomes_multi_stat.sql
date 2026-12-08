-- 19: Judging long contracts by more than WAR. For each contract season played through 2026:
-- availability (games, plate appearances or innings), rate stats against league average
-- (OPS+ and ERA+, where 100 = league average), Baseball-Reference WAR, and cost per WAR against
-- FanGraphs' 2020-2026 free-agent market price ($10.62M per WAR).
-- Salary paid to date = headline AAV x seasons elapsed, with 2020 counted at 60/162 (prorated pay).
-- bWAR and FanGraphs fWAR use different pitching and fielding models; treat cost per WAR as a range.
WITH c AS (
    SELECT player, club, first_season, contract_years, total_usd, total_usd / contract_years AS aav,
           LEAST(first_season + contract_years - 1, 2026) AS last_counted
    FROM ref.notable_contracts
    WHERE first_season <= 2026 AND player <> 'Bobby Bonilla'
),
seasons AS (
    SELECT c.player, gs AS season FROM c CROSS JOIN LATERAL generate_series(c.first_season, c.last_counted) gs
),
s AS (
    SELECT b.* FROM stg.bref_player_seasons b
    JOIN c USING (player)
    WHERE b.season BETWEEN c.first_season AND c.last_counted
      AND NOT (b.team LIKE '%TM' AND false)
      AND NOT EXISTS (SELECT 1 FROM stg.bref_player_seasons m
                      WHERE m.player = b.player AND m.season = b.season AND m.stat_group = b.stat_group
                        AND m.team LIKE '%TM' AND b.team NOT LIKE '%TM')
),
agg AS (
    SELECT player,
           sum(games) FILTER (WHERE stat_group = 'bat')                             AS games_batting,
           sum(pa)                                                                   AS pa,
           round(sum(ops_plus * pa)::numeric / NULLIF(sum(pa) FILTER (WHERE ops_plus IS NOT NULL), 0), 0) AS ops_plus_pa_weighted,
           sum(games_started) FILTER (WHERE stat_group = 'pit')                     AS starts,
           round(sum(ip), 1)                                                         AS ip,
           round(sum(era_plus * ip) / NULLIF(sum(ip) FILTER (WHERE era_plus IS NOT NULL), 0), 0) AS era_plus_ip_weighted,
           sum(bwar)                                                                 AS bwar
    FROM s GROUP BY player
)
SELECT c.player, c.club,
       c.first_season || '-' || (c.first_season + c.contract_years - 1)              AS contract_span,
       c.last_counted - c.first_season + 1                                           AS seasons_counted,
       a.games_batting, a.pa, a.ops_plus_pa_weighted,
       a.starts, a.ip, a.era_plus_ip_weighted,
       COALESCE(a.bwar, 0)                                                           AS bwar_total,
       round(COALESCE(a.bwar, 0) / (c.last_counted - c.first_season + 1), 2)         AS bwar_per_season,
       round(c.aav * (SELECT sum(CASE WHEN se.season = 2020 THEN 60.0 / 162 ELSE 1 END)
                      FROM seasons se WHERE se.player = c.player) / 1e6, 1)          AS salary_to_date_m,
       round(c.aav * (SELECT sum(CASE WHEN se.season = 2020 THEN 60.0 / 162 ELSE 1 END)
                      FROM seasons se WHERE se.player = c.player)
             / NULLIF(GREATEST(a.bwar, 0), 0) / 1e6, 1)                              AS cost_per_bwar_m,
       round(COALESCE(a.bwar, 0) * d.usd_per_war / 1e6, 1)                           AS market_value_of_bwar_m,
       round((COALESCE(a.bwar, 0) * d.usd_per_war
              - c.aav * (SELECT sum(CASE WHEN se.season = 2020 THEN 60.0 / 162 ELSE 1 END)
                         FROM seasons se WHERE se.player = c.player)) / 1e6, 1)      AS surplus_vs_market_m,
       (c.first_season <= 2020 AND c.last_counted >= 2020)                           AS includes_2020
FROM c
LEFT JOIN agg a USING (player)
CROSS JOIN ref.dollars_per_war d
WHERE d.benchmark = 'fa_overall_avg_2020_2026'
ORDER BY surplus_vs_market_m DESC;
