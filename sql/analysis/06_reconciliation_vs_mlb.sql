-- 06: Reconcile modeled floor/cap impact to MLB's published totals, then test whether
-- the gap can be explained by one uniform per-club payroll adjustment.
WITH modeled AS (
    SELECT i.side, i.club_count AS mlb_clubs, i.total_change_usd AS mlb_total,
           count(*) FILTER (WHERE (i.side = 'floor' AND e.gap_to_floor_usd > 0) OR (i.side = 'cap' AND e.excess_over_cap_usd > 0)) AS modeled_clubs,
           CASE i.side WHEN 'floor' THEN sum(e.gap_to_floor_usd) ELSE sum(e.excess_over_cap_usd) END AS modeled_total
    FROM ref.mlb_reported_impact i
    JOIN mart.cap_floor_exposure e USING (proposal_id)
    GROUP BY i.side, i.club_count, i.total_change_usd
)
SELECT side, mlb_clubs, modeled_clubs,
       round(mlb_total / 1e6, 1)                                   AS mlb_total_m,
       round(modeled_total / 1e6, 1)                               AS modeled_total_m,
       round((modeled_total - mlb_total) / 1e6, 1)                 AS variance_m,
       round(100 * (modeled_total - mlb_total) / mlb_total, 1)     AS variance_pct,
       -- Uniform offset that would close the gap: floor gap shrinks as payroll rises; cap excess grows.
       round(CASE side WHEN 'floor' THEN (modeled_total - mlb_total) / mlb_clubs
                       ELSE (mlb_total - modeled_total) / mlb_clubs END / 1e6, 2) AS implied_uniform_offset_m,
       (SELECT string_agg(team || ' $' || round(cbt_payroll_usd / 1e6, 1) || 'M', ', ')
          FROM mart.cap_floor_exposure
         WHERE proposal_id = 'MLB_2026_11_03'
           AND band_status = 'Inside band'
           AND cbt_payroll_usd BETWEEN cap_usd - 3e6 AND cap_usd)  AS clubs_within_3m_below_cap
FROM modeled
ORDER BY side DESC;
