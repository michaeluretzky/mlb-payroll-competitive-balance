-- 14: Reconciliation of the study's Spotrac luxury-tax payrolls against AP year-end luxury-tax payrolls
-- (figures AP obtains from MLB, published on Cot's Baseball Contracts). 2026 is excluded: the AP
-- year-end figures for 2026 are still rounded estimates.
WITH j AS (
    SELECT p.season, p.source_team_code AS team, p.cbt_payroll_usd AS spotrac, h.cbt_40man_payroll_usd AS ap,
           (p.cbt_payroll_usd - h.cbt_40man_payroll_usd) / h.cbt_40man_payroll_usd AS pct_diff
    FROM core.fct_team_season_payroll p
    JOIN core.fct_team_season_payroll_history h USING (season, mlb_team_id)
    WHERE p.season BETWEEN 2021 AND 2025
),
rk AS (
    SELECT season, rank() OVER (PARTITION BY season ORDER BY spotrac) r1, rank() OVER (PARTITION BY season ORDER BY ap) r2 FROM j
)
SELECT j.season::text AS season, count(*) AS clubs,
       round(100 * avg(pct_diff)::numeric, 2)                                       AS mean_pct_diff,
       round(100 * (percentile_cont(0.5) WITHIN GROUP (ORDER BY abs(pct_diff)))::numeric, 2) AS median_abs_pct_diff,
       round(100 * max(abs(pct_diff))::numeric, 2)                                  AS max_abs_pct_diff,
       (SELECT round(corr(r1, r2)::numeric, 3) FROM rk WHERE rk.season = j.season)  AS spearman_rank_corr,
       round(sum(spotrac) / 1e9, 3) AS spotrac_league_total_b,
       round(sum(ap) / 1e9, 3)      AS ap_league_total_b
FROM j GROUP BY j.season
UNION ALL
SELECT 'All 2021-2025', count(*),
       round(100 * avg(pct_diff)::numeric, 2),
       round(100 * (percentile_cont(0.5) WITHIN GROUP (ORDER BY abs(pct_diff)))::numeric, 2),
       round(100 * max(abs(pct_diff))::numeric, 2),
       NULL, round(sum(spotrac) / 1e9, 3), round(sum(ap) / 1e9, 3)
FROM j
ORDER BY 1;
