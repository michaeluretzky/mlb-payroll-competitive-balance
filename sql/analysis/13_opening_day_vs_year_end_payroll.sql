-- 13: Reverse-causality check. Year-end payroll can rise because a club is winning (deadline buyers)
-- or fall because it is losing (sellers). Opening-day payroll is fixed before results exist.
-- If payroll only tracked winning after the fact, the opening-day link would be much weaker.
-- Seasons 2012-2025 with AP year-end luxury-tax payroll; 2020 excluded; 2026 year-end is provisional.
WITH t AS (
    SELECT season, team, od_payroll_index, cbt_payroll_index, win_pct,
           cbt_payroll_index - od_payroll_index AS in_season_shift
    FROM mart.team_season_long
    WHERE season BETWEEN 2012 AND 2025 AND NOT is_short_season
)
SELECT 'Opening-day payroll index vs win %'                            AS measure, count(*) AS n,
       round(corr(od_payroll_index, win_pct)::numeric, 3)               AS r,
       round(tanh(atanh(corr(od_payroll_index, win_pct)) - 1.96 / sqrt(count(*) - 3))::numeric, 3) AS ci_low,
       round(tanh(atanh(corr(od_payroll_index, win_pct)) + 1.96 / sqrt(count(*) - 3))::numeric, 3) AS ci_high
FROM t
UNION ALL
SELECT 'Year-end luxury-tax payroll index (AP) vs win %', count(*),
       round(corr(cbt_payroll_index, win_pct)::numeric, 3),
       round(tanh(atanh(corr(cbt_payroll_index, win_pct)) - 1.96 / sqrt(count(*) - 3))::numeric, 3),
       round(tanh(atanh(corr(cbt_payroll_index, win_pct)) + 1.96 / sqrt(count(*) - 3))::numeric, 3)
FROM t
UNION ALL
SELECT 'In-season shift (year-end index minus opening-day index) vs win %', count(*),
       round(corr(in_season_shift, win_pct)::numeric, 3),
       round(tanh(atanh(corr(in_season_shift, win_pct)) - 1.96 / sqrt(count(*) - 3))::numeric, 3),
       round(tanh(atanh(corr(in_season_shift, win_pct)) + 1.96 / sqrt(count(*) - 3))::numeric, 3)
FROM t
UNION ALL
SELECT 'Opening-day index vs year-end luxury-tax index (how much payroll moves in season)', count(*),
       round(corr(od_payroll_index, cbt_payroll_index)::numeric, 3),
       round(tanh(atanh(corr(od_payroll_index, cbt_payroll_index)) - 1.96 / sqrt(count(*) - 3))::numeric, 3),
       round(tanh(atanh(corr(od_payroll_index, cbt_payroll_index)) + 1.96 / sqrt(count(*) - 3))::numeric, 3)
FROM t;
