-- 05: What MLB's 2028 cap ($258.2M) and floor ($180.2M) would mean for each club, on 2026 CBT payroll.
SELECT team, team_name, division_name,
       round(cbt_payroll_usd / 1e6, 1)                 AS cbt_payroll_2026_m,
       wins                                            AS wins_2026,
       made_postseason                                 AS postseason_2026,
       band_status,
       round(gap_to_floor_usd / 1e6, 1)                AS raise_to_floor_m,
       pct_raise_needed                                AS raise_to_floor_pct,
       round(gap_to_single_season_min_usd / 1e6, 1)    AS raise_to_90pct_min_m,
       round(excess_over_cap_usd / 1e6, 1)             AS cut_to_cap_m,
       CASE WHEN gap_to_floor_usd > 0 THEN rank() OVER (ORDER BY gap_to_floor_usd DESC) END AS floor_gap_rank
FROM mart.cap_floor_exposure
WHERE proposal_id = 'MLB_2026_11_03'
ORDER BY cbt_payroll_usd;
