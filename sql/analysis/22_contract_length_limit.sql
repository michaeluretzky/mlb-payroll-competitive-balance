-- 22: What a five-year contract limit would have changed for the study's long contracts.
-- Splits each contract into years 1-5 and years 6+ (seasons through 2026). Pay = headline AAV per season,
-- 2020 prorated at 60/162. bWAR from Baseball-Reference. Static: assumes the same AAV under a shorter deal.
WITH c AS (
    SELECT player, club, first_season, contract_years, total_usd / contract_years AS aav,
           LEAST(first_season + contract_years - 1, 2026) AS last_counted
    FROM ref.notable_contracts
    WHERE first_season <= 2026 AND player <> 'Bobby Bonilla'
),
yrs AS (
    SELECT c.player, gs AS season, gs - c.first_season + 1 AS contract_year,
           c.aav * CASE WHEN gs = 2020 THEN 60.0 / 162 ELSE 1 END AS pay
    FROM c CROSS JOIN LATERAL generate_series(c.first_season, c.last_counted) gs
),
w AS (
    SELECT b.player, b.season, sum(b.bwar) AS bwar
    FROM stg.bref_player_seasons b
    WHERE NOT EXISTS (SELECT 1 FROM stg.bref_player_seasons m
                      WHERE m.player = b.player AND m.season = b.season AND m.stat_group = b.stat_group
                        AND m.team LIKE '%TM' AND b.team NOT LIKE '%TM')
    GROUP BY 1, 2
)
SELECT c.player, c.club, c.contract_years,
       round(sum(COALESCE(w.bwar, 0)) FILTER (WHERE y.contract_year <= 5), 1)   AS bwar_years_1_5,
       round(sum(y.pay) FILTER (WHERE y.contract_year <= 5) / 1e6, 1)            AS pay_years_1_5_m,
       count(*) FILTER (WHERE y.contract_year > 5)                               AS seasons_after_5_through_2026,
       round(sum(COALESCE(w.bwar, 0)) FILTER (WHERE y.contract_year > 5), 1)    AS bwar_after_5,
       round(COALESCE(sum(y.pay) FILTER (WHERE y.contract_year > 5), 0) / 1e6, 1) AS pay_after_5_m,
       GREATEST(c.contract_years - 5, 0)                                         AS total_years_beyond_5
FROM c JOIN yrs y USING (player) LEFT JOIN w ON w.player = y.player AND w.season = y.season
GROUP BY c.player, c.club, c.contract_years
ORDER BY pay_after_5_m DESC, c.player;
