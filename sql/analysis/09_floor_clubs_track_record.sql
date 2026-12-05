-- 09: The 12 clubs below the floor: how have they performed on their budgets, 2021-2026?
SELECT t.team, t.team_name,
       round(max(t.cbt_payroll_usd) FILTER (WHERE t.season = 2026) / 1e6, 1)  AS payroll_2026_m,
       round(avg(t.payroll_index), 2)                                         AS avg_payroll_index_6yr,
       round(avg(t.wins), 1)                                                  AS avg_wins_6yr,
       count(*) FILTER (WHERE t.made_postseason)                              AS postseason_apps_6yr,
       round(sum(t.wins_vs_payroll_expectation), 1)                           AS wins_vs_expectation_6yr,
       round((regr_slope(t.cbt_payroll_usd, t.season) / 1e6)::numeric, 1)    AS payroll_trend_m_per_yr,
       max(e.pct_raise_needed)                                                AS raise_to_floor_pct
FROM mart.team_season t
JOIN mart.cap_floor_exposure e
  ON e.team = t.team
 AND e.proposal_id = 'MLB_2026_11_03'   -- the view holds one row per proposal x club; filter to avoid fan-out
 AND e.band_status = 'Below floor'
GROUP BY t.team, t.team_name
ORDER BY wins_vs_expectation_6yr DESC;
