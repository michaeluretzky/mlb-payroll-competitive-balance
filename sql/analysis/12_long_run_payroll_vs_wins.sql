-- 12: Twenty-season view, 2006-2026, on opening-day payroll (set before any game is played).
-- Each row: Pearson r between payroll index and an outcome, with a 95% Fisher-z interval, and the
-- slope in wins per 162 games for +0.25 of league-average payroll (about $55M at 2026 levels).
-- Outcomes: win %, Pythagorean win % (luck-adjusted, from runs) and run differential per game.
-- 2020 is reported alone: 60 games, prorated pay, and a 16-team postseason.
WITH t AS (
    SELECT season, era, is_short_season, od_payroll_index AS x,
           win_pct, pythag_win_pct, run_diff_per_game
    FROM mart.team_season_long
),
samples AS (
    SELECT 'Season ' || season AS sample, season AS sort_key, x, win_pct, pythag_win_pct, run_diff_per_game FROM t
    UNION ALL SELECT 'Era ' || era, 3000 + min(season) OVER (PARTITION BY era), x, win_pct, pythag_win_pct, run_diff_per_game FROM t
    UNION ALL SELECT 'Pooled 2006-2026 excluding 2020 (600 club-seasons)', 4001, x, win_pct, pythag_win_pct, run_diff_per_game FROM t WHERE NOT is_short_season
    UNION ALL SELECT 'Pooled 2006-2026 including 2020 (630 club-seasons)', 4002, x, win_pct, pythag_win_pct, run_diff_per_game FROM t
),
stats AS (
    SELECT sample, min(sort_key) AS sort_key, count(*) AS n,
           corr(x, win_pct) AS r_win, corr(x, pythag_win_pct) AS r_pythag, corr(x, run_diff_per_game) AS r_rd,
           regr_slope(win_pct, x) AS b_win
    FROM samples GROUP BY sample
)
SELECT sample, n,
       round(r_win::numeric, 3)                                                         AS r_win_pct,
       round(tanh(atanh(r_win) - 1.96 / sqrt(n - 3))::numeric, 3)                       AS r_win_ci_low,
       round(tanh(atanh(r_win) + 1.96 / sqrt(n - 3))::numeric, 3)                       AS r_win_ci_high,
       round((r_win * r_win)::numeric, 3)                                               AS r_squared,
       round(r_pythag::numeric, 3)                                                      AS r_pythag_win_pct,
       round(r_rd::numeric, 3)                                                          AS r_run_diff_per_game,
       round((b_win * 0.25 * 162)::numeric, 1)                                          AS wins_per_162_for_plus_25pct_payroll,
       CASE WHEN tanh(atanh(r_win) - 1.96 / sqrt(n - 3)) > 0 THEN 'yes' ELSE 'no' END   AS significant_at_5pct
FROM stats
ORDER BY sort_key, sample;
