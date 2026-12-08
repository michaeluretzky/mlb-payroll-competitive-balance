-- 15: Ability to pay. 2025 AP year-end luxury-tax payroll vs Forbes 2025 revenue (net of revenue
-- sharing and stadium debt service; excludes playoff revenue). Also shows what the proposed $180.2M
-- floor would cost each club as a share of its revenue. Forbes figures are estimates, not audited.
WITH j AS (
    SELECT f.current_abbreviation AS team, h.cbt_40man_payroll_usd AS payroll, fr.revenue_usd AS revenue,
           fr.operating_income_usd AS op_income, fr.franchise_value_usd AS value, pr.floor_usd
    FROM core.fct_team_season_payroll_history h
    JOIN core.dim_franchise f USING (mlb_team_id)
    JOIN ref.forbes_team_revenue fr ON fr.team_abbreviation = f.current_abbreviation
    CROSS JOIN ref.cba_proposal pr
    WHERE h.season = 2025 AND pr.proposal_id = 'MLB_2026_11_03'
)
SELECT team,
       round(payroll / 1e6, 1)                         AS payroll_2025_m,
       round(revenue / 1e6, 0)                         AS revenue_2025_m,
       round(100 * payroll / revenue, 1)               AS payroll_pct_of_revenue,
       round(op_income / 1e6, 0)                       AS operating_income_m,
       round(value / 1e9, 2)                           AS franchise_value_b,
       round(100 * floor_usd / revenue, 1)             AS proposed_floor_pct_of_revenue,
       round(GREATEST(floor_usd - payroll, 0) / 1e6, 1) AS gap_to_floor_m,
       rank() OVER (ORDER BY payroll / revenue)         AS rank_lowest_share
FROM j
UNION ALL
SELECT 'MLB (all 30)', round(sum(payroll) / 1e6, 1), round(sum(revenue) / 1e6, 0),
       round(100 * sum(payroll) / sum(revenue), 1), round(sum(op_income) / 1e6, 0), round(sum(value) / 1e9, 2),
       round(100 * avg(floor_usd) * 30 / sum(revenue), 1), round(sum(GREATEST(floor_usd - payroll, 0)) / 1e6, 1), NULL
FROM j
ORDER BY rank_lowest_share NULLS LAST, team;
