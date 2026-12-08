-- 18: Alternatives to a hard cap, applied to 2026 luxury-tax payrolls. Static arithmetic only:
-- no club is assumed to change behavior, so these are sizes of the effect, not forecasts.
--   A  status quo
--   B  MLB proposal: floor $180.2M and cap $258.2M
--   C  floor only at $180.2M, no cap
--   D  revenue-linked floor: each club spends at least 50% of its Forbes 2025 revenue, no cap
--   E  status quo, with the luxury-tax money collected in 2026 compared to the floor gap
--   F  status quo with luxury-tax rates doubled (static: the bill doubles, payrolls unchanged)
--   G  players' union counter: floor of $150M, no cap (Sportico, Oct. 29, 2026)
WITH base AS (
    SELECT t.team, t.cbt_payroll_usd AS p, t.est_tax_bill_usd AS tax, pr.floor_usd, pr.cap_usd, fr.revenue_usd
    FROM mart.team_season t
    CROSS JOIN ref.cba_proposal pr
    JOIN ref.forbes_team_revenue fr ON fr.team_abbreviation = t.team
    WHERE t.season = 2026 AND pr.proposal_id = 'MLB_2026_11_03'
),
long AS (
    SELECT 'A. Status quo 2026' AS scenario, team, p AS payroll, tax AS tax_bill FROM base
    UNION ALL SELECT 'B. MLB proposal (floor $180.2M + cap $258.2M)', team, LEAST(GREATEST(p, floor_usd), cap_usd), 0 FROM base
    UNION ALL SELECT 'C. Floor only ($180.2M), no cap', team, GREATEST(p, floor_usd), tax FROM base
    UNION ALL SELECT 'D. Floor = 50% of club revenue, no cap', team, GREATEST(p, 0.5 * revenue_usd), tax FROM base
    UNION ALL SELECT 'F. Luxury-tax rates doubled (static)', team, p, 2 * tax FROM base
    UNION ALL SELECT 'G. Players'' union floor ($150M), no cap', team, GREATEST(p, 150e6), tax FROM base
),
g AS (
    SELECT a.scenario, sum(abs(a.payroll - b.payroll)) / (2 * count(*) * avg(a.payroll)) AS gini
    FROM long a JOIN long b USING (scenario) GROUP BY a.scenario
),
sq AS (SELECT team, p FROM base)
SELECT l.scenario,
       round(sum(l.payroll) / 1e9, 3)                                        AS league_payroll_b,
       round(sum(GREATEST(l.payroll - sq.p, 0)) / 1e6, 1)                   AS added_spending_m,
       round(sum(GREATEST(sq.p - l.payroll, 0)) / 1e6, 1)                   AS removed_spending_m,
       count(*) FILTER (WHERE l.payroll <> sq.p)                            AS clubs_changed,
       round(max(l.payroll) / min(l.payroll), 2)                            AS top_to_bottom_ratio,
       round(g.gini::numeric, 3)                                            AS payroll_gini,
       round(sum(l.tax_bill) / 1e6, 1)                                      AS luxury_tax_collected_m
FROM long l JOIN sq USING (team) JOIN g USING (scenario)
GROUP BY l.scenario, g.gini
UNION ALL
SELECT 'E. 2026 luxury-tax money vs total floor gap (MLB reported $636M)',
       NULL,
       round((SELECT sum(GREATEST(floor_usd - p, 0)) FROM base) / 1e6, 1),
       NULL,
       (SELECT count(*) FROM base WHERE p < floor_usd),
       NULL, NULL,
       round((SELECT sum(tax) FROM base) / 1e6, 1)
ORDER BY 1;
