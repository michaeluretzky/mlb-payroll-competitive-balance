-- 10: How reliable are the payroll-wins estimates?
-- For each sample: Pearson r with a 95% Fisher-z confidence interval, a t-test on the slope,
-- a 95% CI on the slope, and what the Cardinals' 2026 gap to the floor implies in wins.
--   season rows   : wins on CBT payroll dollars within one season (n = 30)
--   pooled        : win% on payroll index, all 180 club-seasons (clubs repeat, so rows are not independent)
--   between clubs : six-season franchise averages (n = 30, one row per club)
--   within clubs  : each club's deviation from its own six-season average (removes stable club effects
--                   such as market size or front-office quality; df = n - clubs - 1)
-- t critical values (two-sided, 5%): df 28 = 2.048, df 149 = 1.976, df 178 = 1.973.
WITH ts AS (
    SELECT season, mlb_team_id, team, cbt_payroll_usd, payroll_index, wins, win_pct
    FROM mart.team_season
),
stl_gap AS (  -- dollars the Cardinals need to reach the floor, and that gap as a share of 2026 league-average payroll
    SELECT e.gap_to_floor_usd,
           e.gap_to_floor_usd / (SELECT avg(cbt_payroll_usd) FROM ts WHERE season = e.payroll_basis_season) AS gap_index
    FROM mart.cap_floor_exposure e
    WHERE e.team = 'STL' AND e.proposal_id = 'MLB_2026_11_03'
),
franchise_avg AS (
    SELECT mlb_team_id, avg(payroll_index) AS idx, avg(win_pct) AS wpct
    FROM ts GROUP BY mlb_team_id
),
within AS (
    SELECT t.payroll_index - f.idx AS d_idx, t.win_pct - f.wpct AS d_wpct
    FROM ts t JOIN franchise_avg f USING (mlb_team_id)
),
samples AS (
    -- x unit: season rows use $10M of payroll; index rows use +0.10 of league-average payroll.
    -- y unit: wins (index rows convert win% to wins over 162 games).
    SELECT season::text AS sample, 1 AS sort_group, season AS sort_key,
           count(*) AS n, count(*) - 2 AS df,
           corr(cbt_payroll_usd, wins) AS r,
           regr_slope(wins, cbt_payroll_usd) * 1e7 AS slope,
           sqrt(regr_syy(wins, cbt_payroll_usd) * (1 - regr_r2(wins, cbt_payroll_usd))
                / (count(*) - 2) / regr_sxx(wins, cbt_payroll_usd)) * 1e7 AS se_slope,
           'wins per $10M' AS slope_unit,
           (SELECT gap_to_floor_usd FROM stl_gap) / 1e7 AS stl_gap_x
    FROM ts GROUP BY season
    UNION ALL
    SELECT 'pooled 2021-2026', 2, 0, count(*), count(*) - 2,
           corr(payroll_index, win_pct),
           regr_slope(win_pct, payroll_index) * 0.10 * 162,
           sqrt(regr_syy(win_pct, payroll_index) * (1 - regr_r2(win_pct, payroll_index))
                / (count(*) - 2) / regr_sxx(win_pct, payroll_index)) * 0.10 * 162,
           'wins per +0.10 payroll index',
           (SELECT gap_index FROM stl_gap) / 0.10
    FROM ts
    UNION ALL
    SELECT 'between clubs (6-season averages)', 3, 0, count(*), count(*) - 2,
           corr(idx, wpct),
           regr_slope(wpct, idx) * 0.10 * 162,
           sqrt(regr_syy(wpct, idx) * (1 - regr_r2(wpct, idx)) / (count(*) - 2) / regr_sxx(wpct, idx)) * 0.10 * 162,
           'wins per +0.10 payroll index',
           (SELECT gap_index FROM stl_gap) / 0.10
    FROM franchise_avg
    UNION ALL
    SELECT 'within clubs (vs own average)', 4, 0, count(*), count(*) - (SELECT count(*) FROM franchise_avg) - 1,
           corr(d_idx, d_wpct),
           regr_slope(d_wpct, d_idx) * 0.10 * 162,
           sqrt(regr_syy(d_wpct, d_idx) * (1 - regr_r2(d_wpct, d_idx))
                / (count(*) - (SELECT count(*) FROM franchise_avg) - 1) / regr_sxx(d_wpct, d_idx)) * 0.10 * 162,
           'wins per +0.10 payroll index',
           (SELECT gap_index FROM stl_gap) / 0.10
    FROM within
),
stats AS (
    SELECT s.*,
           CASE WHEN df >= 149 AND df < 178 THEN 1.976 WHEN df >= 178 THEN 1.973 ELSE 2.048 END AS t_crit,
           atanh(r) AS z, 1 / sqrt(n - 3) AS se_z
    FROM samples s
)
SELECT sample, n, df,
       round(r::numeric, 3)                              AS r,
       round(tanh(z - 1.96 * se_z)::numeric, 3)          AS r_ci95_low,
       round(tanh(z + 1.96 * se_z)::numeric, 3)          AS r_ci95_high,
       round((slope / se_slope)::numeric, 2)             AS t_stat,
       (abs(slope / se_slope) > t_crit)                  AS significant_5pct,
       slope_unit,
       round(slope::numeric, 2)                          AS slope,
       round((slope - t_crit * se_slope)::numeric, 2)    AS slope_ci95_low,
       round((slope + t_crit * se_slope)::numeric, 2)    AS slope_ci95_high,
       round((slope * stl_gap_x)::numeric, 1)                         AS stl_gap_wins,
       round(((slope - t_crit * se_slope) * stl_gap_x)::numeric, 1)   AS stl_gap_wins_ci95_low,
       round(((slope + t_crit * se_slope) * stl_gap_x)::numeric, 1)   AS stl_gap_wins_ci95_high
FROM stats
ORDER BY sort_group, sort_key;
