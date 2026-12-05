-- 08: Mechanical effect of the band on 2026 payroll dispersion: clamp each club to [floor, cap]
-- (full compliance) and to [90% of floor, cap] (allowed single-season minimum).
WITH p AS (
    SELECT t.team, t.cbt_payroll_usd AS actual,
           LEAST(GREATEST(t.cbt_payroll_usd, pr.floor_usd), pr.cap_usd)                                    AS full_band,
           LEAST(GREATEST(t.cbt_payroll_usd, pr.floor_usd * pr.floor_min_single_season_pct), pr.cap_usd)    AS min_band
    FROM mart.team_season t CROSS JOIN ref.cba_proposal pr
    WHERE t.season = 2026 AND pr.proposal_id = 'MLB_2026_11_03'
),
long AS (
    SELECT 'A. Actual 2026' AS scenario, team, actual AS payroll FROM p
    UNION ALL SELECT 'B. Band at 90% floor minimum', team, min_band FROM p
    UNION ALL SELECT 'C. Full band (floor to cap)', team, full_band FROM p
),
g AS (
    SELECT a.scenario, sum(abs(a.payroll - b.payroll)) / (2 * count(*) * avg(a.payroll)) AS gini
    FROM long a JOIN long b USING (scenario) GROUP BY a.scenario
)
SELECT l.scenario,
       round(sum(l.payroll) / 1e9, 3)                       AS league_payroll_b,
       round(avg(l.payroll) / 1e6, 1)                       AS avg_payroll_m,
       round(max(l.payroll) / min(l.payroll), 2)            AS top_to_bottom_ratio,
       round((stddev_pop(l.payroll) / avg(l.payroll))::numeric, 3) AS coeff_of_variation,
       round(g.gini::numeric, 3)                            AS payroll_gini
FROM long l JOIN g USING (scenario)
GROUP BY l.scenario, g.gini
ORDER BY l.scenario;
