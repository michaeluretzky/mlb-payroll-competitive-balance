-- 11: Deferred salary and long guarantees. How much of each contract is pushed into the future,
-- how far past the last season the club keeps paying, what the luxury tax counts versus the
-- headline value, and what a contract cost per game when the player did not stay on the field.
SELECT player, club, category,
       first_season,
       first_season + contract_years - 1                                    AS last_season,
       round(total_usd / 1e6, 1)                                            AS total_m,
       round(deferred_usd / 1e6, 1)                                         AS deferred_m,
       round(100 * deferred_usd / total_usd, 1)                             AS deferred_pct,
       round(total_usd / contract_years / 1e6, 1)                           AS headline_aav_m,
       round(cbt_aav_usd / 1e6, 1)                                          AS cbt_aav_m,
       round(100 * (1 - cbt_aav_usd / (total_usd / contract_years)), 1)     AS cbt_discount_pct,
       deferred_paid_through,
       CASE WHEN deferred_paid_through IS NOT NULL
            THEN GREATEST(deferred_paid_through - (first_season + contract_years - 1), 0) END AS years_paid_after_last_season,
       games_played, games_possible,
       round(100.0 * games_played / NULLIF(games_possible, 0), 1)           AS pct_games_available,
       round(total_usd / NULLIF(games_played, 0) / 1e6, 2)                  AS cost_per_game_m,
       outcome_note, source_url
FROM ref.notable_contracts
ORDER BY category, deferred_usd DESC, total_usd DESC;
