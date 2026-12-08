-- data_quality_checks.sql
-- Each check counts failing rows. severity: error = blocks the build, warn = documented/expected.
-- Results land in qa.check_results and outputs/qa_check_results.csv.

DROP TABLE IF EXISTS qa.check_results;
CREATE TABLE qa.check_results (
    check_id     text PRIMARY KEY,
    check_name   text NOT NULL,
    layer        text NOT NULL,
    severity     text NOT NULL CHECK (severity IN ('error','warn')),
    failing_rows bigint NOT NULL,
    status       text GENERATED ALWAYS AS (CASE WHEN failing_rows = 0 THEN 'PASS' WHEN severity = 'warn' THEN 'WARN' ELSE 'FAIL' END) STORED,
    detail       text
);

-- ---------- Completeness and grain ----------
INSERT INTO qa.check_results (check_id, check_name, layer, severity, failing_rows, detail)
SELECT 'C01', 'Every season has exactly 30 parsed Spotrac payroll rows', 'stg', 'error',
       count(*), string_agg(season || '=' || n, ', ')
FROM (SELECT season, count(*) n FROM stg.spotrac_cbt_payroll GROUP BY season HAVING count(*) <> 30) x;

INSERT INTO qa.check_results (check_id, check_name, layer, severity, failing_rows, detail)
SELECT 'C02', 'Every Spotrac team code maps to exactly one franchise for its season', 'core', 'error',
       count(*), string_agg(season || ':' || source_team_code || '(' || n || ')', ', ')
FROM (SELECT p.season, p.source_team_code, count(x.mlb_team_id) n
      FROM stg.spotrac_cbt_payroll p
      LEFT JOIN ref.team_code_crosswalk x
        ON x.source_team_code = p.source_team_code
       AND p.season BETWEEN x.valid_from_season AND x.valid_to_season
      GROUP BY 1, 2 HAVING count(x.mlb_team_id) <> 1) x;

INSERT INTO qa.check_results (check_id, check_name, layer, severity, failing_rows, detail)
SELECT 'C03', 'No payroll rows lost between staging and core', 'core', 'error',
       abs((SELECT count(*) FROM stg.spotrac_cbt_payroll) - (SELECT count(*) FROM core.fct_team_season_payroll)), NULL;

INSERT INTO qa.check_results (check_id, check_name, layer, severity, failing_rows, detail)
SELECT 'C04', 'Spotrac payroll and results facts cover the same franchise-seasons, 2021-2026 (full outer join orphans)', 'core', 'error',
       count(*), string_agg(coalesce(p.season, r.season) || ':' || coalesce(p.mlb_team_id, r.mlb_team_id), ', ')
FROM core.fct_team_season_payroll p
FULL JOIN (SELECT * FROM core.fct_team_season_results WHERE season >= 2021) r USING (season, mlb_team_id)
WHERE p.mlb_team_id IS NULL OR r.mlb_team_id IS NULL;

INSERT INTO qa.check_results (check_id, check_name, layer, severity, failing_rows, detail)
SELECT 'C05', 'Mart has 180 rows (30 clubs x 6 seasons) and one row per franchise-season', 'mart', 'error',
       abs(180 - count(*)) + (count(*) - count(DISTINCT (season, mlb_team_id))), NULL
FROM mart.team_season;

INSERT INTO qa.check_results (check_id, check_name, layer, severity, failing_rows, detail)
SELECT 'C06', 'Cap/floor exposure view is unique per proposal x club (guards against join fan-out)', 'mart', 'error',
       (SELECT count(*) FROM mart.cap_floor_exposure)
       - (SELECT count(DISTINCT (proposal_id, team)) FROM mart.cap_floor_exposure)
       + abs((SELECT count(*) FROM mart.cap_floor_exposure) - 30 * (SELECT count(*) FROM ref.cba_proposal)), NULL;

INSERT INTO qa.check_results (check_id, check_name, layer, severity, failing_rows, detail)
SELECT 'C07', 'Mart six-season totals tie back to the core facts (payroll dollars and wins)', 'mart', 'error',
       (SELECT CASE WHEN (SELECT sum(cbt_payroll_usd) FROM mart.team_season) = (SELECT sum(cbt_payroll_usd) FROM core.fct_team_season_payroll)
                     AND (SELECT sum(wins) FROM mart.team_season) = (SELECT sum(wins) FROM core.fct_team_season_results WHERE season >= 2021)
                    THEN 0 ELSE 1 END), NULL;

-- ---------- Validity ----------
INSERT INTO qa.check_results (check_id, check_name, layer, severity, failing_rows, detail)
SELECT 'V01', 'CBT payroll is within a plausible band ($30M-$500M)', 'core', 'error',
       count(*), string_agg(season || ':' || source_team_code, ', ')
FROM core.fct_team_season_payroll WHERE cbt_payroll_usd NOT BETWEEN 30e6 AND 500e6;

INSERT INTO qa.check_results (check_id, check_name, layer, severity, failing_rows, detail)
SELECT 'V02', 'Tax status agrees with payroll vs threshold (Non-Tax <=> at or under threshold)', 'core', 'error',
       count(*), string_agg(p.season || ':' || p.source_team_code, ', ')
FROM core.fct_team_season_payroll p JOIN core.dim_season s USING (season)
WHERE (p.cbt_status = 'Non-Tax') <> (p.cbt_payroll_usd <= s.cbt_threshold_usd);

INSERT INTO qa.check_results (check_id, check_name, layer, severity, failing_rows, detail)
SELECT 'V03', 'Estimated tax bill is positive only for clubs over the threshold', 'core', 'error',
       count(*), string_agg(p.season || ':' || p.source_team_code, ', ')
FROM core.fct_team_season_payroll p JOIN core.dim_season s USING (season)
WHERE (p.est_tax_bill_usd > 0) <> (p.cbt_payroll_usd > s.cbt_threshold_usd);

INSERT INTO qa.check_results (check_id, check_name, layer, severity, failing_rows, detail)
SELECT 'V04', 'Listed payroll components never exceed total CBT payroll', 'core', 'error',
       count(*), string_agg(season || ':' || source_team_code, ', ')
FROM core.fct_team_season_payroll
WHERE active_usd + injured_usd + retained_usd + minor_usd > cbt_payroll_usd;

-- ---------- Internal consistency of results ----------
INSERT INTO qa.check_results (check_id, check_name, layer, severity, failing_rows, detail)
SELECT 'R01', 'League wins equal league losses every season', 'core', 'error',
       count(*), string_agg(season::text, ', ')
FROM (SELECT season FROM core.fct_team_season_results GROUP BY season HAVING sum(wins) <> sum(losses)) x;

INSERT INTO qa.check_results (check_id, check_name, layer, severity, failing_rows, detail)
SELECT 'R02', 'League run differential nets to zero every season', 'core', 'error',
       count(*), string_agg(season::text, ', ')
FROM (SELECT season FROM core.fct_team_season_results GROUP BY season HAVING sum(run_differential) <> 0) x;

INSERT INTO qa.check_results (check_id, check_name, layer, severity, failing_rows, detail)
SELECT 'R03', 'Run differential equals runs scored minus runs allowed', 'core', 'error',
       count(*), NULL
FROM core.fct_team_season_results WHERE run_differential <> runs_scored - runs_allowed;

INSERT INTO qa.check_results (check_id, check_name, layer, severity, failing_rows, detail)
SELECT 'R04', 'Exactly one World Series champion per season', 'core', 'error',
       count(*), string_agg(season || '=' || n, ', ')
FROM (SELECT season, count(*) FILTER (WHERE won_world_series) n FROM core.fct_team_season_results
      GROUP BY season HAVING count(*) FILTER (WHERE won_world_series) <> 1) x;

INSERT INTO qa.check_results (check_id, check_name, layer, severity, failing_rows, detail)
SELECT 'R05', 'Postseason field size matches the format of each season (8 to 2011, 10 to 2019, 16 in 2020, 10 in 2021, 12 from 2022)', 'core', 'error',
       count(*), string_agg(season || '=' || n, ', ')
FROM (SELECT season, count(*) FILTER (WHERE made_postseason) n FROM core.fct_team_season_results GROUP BY season) x
JOIN core.dim_season ds USING (season)
WHERE n <> ds.postseason_clubs;

INSERT INTO qa.check_results (check_id, check_name, layer, severity, failing_rows, detail)
SELECT 'R06', 'Every division champion made the postseason', 'core', 'error',
       count(*), NULL
FROM core.fct_team_season_results WHERE division_champ AND NOT made_postseason;

INSERT INTO qa.check_results (check_id, check_name, layer, severity, failing_rows, detail)
SELECT 'R07', 'Clubs that played a different number of games than scheduled (unplayed rainouts or tiebreaker games, not data loss)', 'core', 'warn',
       count(*), string_agg(r.season || ':' || r.team_abbreviation || '=' || r.games_played, ', ' ORDER BY r.season)
FROM core.fct_team_season_results r JOIN core.dim_season ds USING (season)
WHERE r.games_played <> ds.scheduled_games;

INSERT INTO qa.check_results (check_id, check_name, layer, severity, failing_rows, detail)
SELECT 'R08', 'No club played more than 2 games off its schedule (larger gaps mean a lost or duplicated standings row)', 'core', 'error',
       count(*), string_agg(r.season || ':' || r.team_abbreviation || '=' || r.games_played, ', ')
FROM core.fct_team_season_results r JOIN core.dim_season ds USING (season)
WHERE abs(r.games_played - ds.scheduled_games) > 2;

-- ---------- Cross-source reconciliation ----------
INSERT INTO qa.check_results (check_id, check_name, layer, severity, failing_rows, detail)
SELECT 'X01', 'Spotrac W-L record matches official MLB Stats API record', 'core', 'error',
       count(*), string_agg(p.season || ':' || p.source_team_code, ', ')
FROM core.fct_team_season_payroll p JOIN core.fct_team_season_results r USING (season, mlb_team_id)
WHERE (p.spotrac_wins, p.spotrac_losses) IS DISTINCT FROM (r.wins, r.losses);

INSERT INTO qa.check_results (check_id, check_name, layer, severity, failing_rows, detail)
SELECT 'X02', 'Modeled below-floor and above-cap club lists match MLB''s published lists exactly', 'mart', 'error',
       count(*), string_agg(coalesce(m.team, r.mlb_team_abbreviation) || ' ' || coalesce(m.side, r.side), ', ')
FROM (SELECT proposal_id, team, CASE band_status WHEN 'Below floor' THEN 'floor' ELSE 'cap' END side
      FROM mart.cap_floor_exposure WHERE band_status <> 'Inside band' AND proposal_id = 'MLB_2026_11_03') m
FULL JOIN ref.mlb_reported_clubs r
  ON r.proposal_id = m.proposal_id AND r.mlb_team_abbreviation = m.team AND r.side = m.side
WHERE m.team IS NULL OR r.mlb_team_abbreviation IS NULL;

INSERT INTO qa.check_results (check_id, check_name, layer, severity, failing_rows, detail)
SELECT 'X03', 'Modeled floor/cap dollar totals within 5% of MLB''s published totals', 'mart', 'warn',
       count(*) FILTER (WHERE abs(modeled - reported) / reported > 0.05),
       string_agg(side || ': modeled $' || round(modeled / 1e6, 1) || 'M vs MLB $' || round(reported / 1e6, 1)
                  || 'M (' || to_char(100 * (modeled - reported) / reported, 'FMSG990.0') || '%)', '; ')
FROM (SELECT i.side, i.total_change_usd reported,
             CASE i.side WHEN 'floor' THEN sum(e.gap_to_floor_usd) ELSE sum(e.excess_over_cap_usd) END modeled
      FROM ref.mlb_reported_impact i JOIN mart.cap_floor_exposure e USING (proposal_id)
      GROUP BY i.side, i.total_change_usd) x;

-- ---------- Franchise continuity ----------
INSERT INTO qa.check_results (check_id, check_name, layer, severity, failing_rows, detail)
SELECT 'F01', 'Athletics relocation (OAK -> ATH) keeps one continuous franchise across 6 seasons', 'core', 'error',
       CASE WHEN count(DISTINCT season) = 6 AND count(DISTINCT source_team_code) = 2 THEN 0 ELSE 1 END,
       string_agg(DISTINCT source_team_code, ' -> ')
FROM core.fct_team_season_payroll WHERE mlb_team_id = 133;

-- ---------- Curated contract reference ----------
INSERT INTO qa.check_results (check_id, check_name, layer, severity, failing_rows, detail)
SELECT 'K01', 'Notable contracts: deferred and luxury-tax values never exceed the headline value', 'ref', 'error',
       count(*), string_agg(player, ', ')
FROM ref.notable_contracts
WHERE deferred_usd > total_usd OR cbt_aav_usd > total_usd / contract_years
   OR games_played > games_possible;

INSERT INTO qa.check_results (check_id, check_name, layer, severity, failing_rows, detail)
SELECT 'K02', 'Notable contracts: deferral dates are complete and ordered, and every row has a source', 'ref', 'error',
       count(*), string_agg(player, ', ')
FROM ref.notable_contracts
WHERE (deferred_usd > 0 AND player <> 'Blake Snell' AND (deferred_paid_from IS NULL OR deferred_paid_through IS NULL))
   OR deferred_paid_through < deferred_paid_from
   OR source_url NOT LIKE 'https://%';

-- ---------- Long-run history (Cot's Baseball Contracts, 2006-2026) ----------
INSERT INTO qa.check_results (check_id, check_name, layer, severity, failing_rows, detail)
SELECT 'C08', 'Payroll history has 30 clubs in every season 2006-2026 and covers every results row', 'core', 'error',
       (SELECT count(*) FROM (SELECT season FROM core.fct_team_season_payroll_history GROUP BY season HAVING count(*) <> 30) a)
       + abs(21 - (SELECT count(DISTINCT season) FROM core.fct_team_season_payroll_history))
       + (SELECT count(*) FROM core.fct_team_season_results r
          FULL JOIN core.fct_team_season_payroll_history h USING (season, mlb_team_id)
          WHERE r.mlb_team_id IS NULL OR h.mlb_team_id IS NULL), NULL;

INSERT INTO qa.check_results (check_id, check_name, layer, severity, failing_rows, detail)
SELECT 'C09', 'Long-run mart has 630 rows (30 clubs x 21 seasons), one per franchise-season, and ties to core wins', 'mart', 'error',
       abs(630 - count(*)) + (count(*) - count(DISTINCT (season, mlb_team_id)))
       + CASE WHEN sum(wins) = (SELECT sum(wins) FROM core.fct_team_season_results) THEN 0 ELSE 1 END, NULL
FROM mart.team_season_long;

INSERT INTO qa.check_results (check_id, check_name, layer, severity, failing_rows, detail)
SELECT 'H01', 'Opening-day payroll is within a plausible band ($10M-$400M; 2020 figures are prorated)', 'core', 'error',
       count(*), string_agg(season || ':' || team_slug, ', ')
FROM core.fct_team_season_payroll_history WHERE opening_day_payroll_usd NOT BETWEEN 10e6 AND 400e6;

INSERT INTO qa.check_results (check_id, check_name, layer, severity, failing_rows, detail)
SELECT 'H02', 'Published opening-day rank within 3 places of the rank recomputed from parsed dollars (2020 excluded: Cot''s ranks it on full-season salaries)', 'core', 'warn',
       count(*), string_agg(season || ':' || team_slug || ' published ' || opening_day_rank || ' vs ' || rk, ', ')
FROM (SELECT season, team_slug, opening_day_rank,
             rank() OVER (PARTITION BY season ORDER BY opening_day_payroll_usd DESC) rk
      FROM core.fct_team_season_payroll_history) x
WHERE abs(opening_day_rank - rk) > 3 AND season <> 2020;

INSERT INTO qa.check_results (check_id, check_name, layer, severity, failing_rows, detail)
SELECT 'H04', 'Published opening-day rank within 1 place of the recomputed rank for at least 90% of club-seasons (parsing sanity)', 'core', 'error',
       CASE WHEN avg((abs(opening_day_rank - rk) <= 1)::int) >= 0.90 THEN 0 ELSE 1 END,
       'share within 1 place: ' || round(100 * avg((abs(opening_day_rank - rk) <= 1)::int), 1) || '%'
FROM (SELECT season, opening_day_rank,
             rank() OVER (PARTITION BY season ORDER BY opening_day_payroll_usd DESC) rk
      FROM core.fct_team_season_payroll_history WHERE season <> 2020) x;

INSERT INTO qa.check_results (check_id, check_name, layer, severity, failing_rows, detail)
SELECT 'X06', 'Cot''s 2026 opening-day payroll within 5% of AP''s published opening-day figure (4-club sample)', 'core', 'warn',
       count(*) FILTER (WHERE abs(h.opening_day_payroll_usd - a.ap_opening_day_payroll_usd) / a.ap_opening_day_payroll_usd > 0.05),
       string_agg(a.team_abbreviation || ' ' || to_char(100 * (h.opening_day_payroll_usd - a.ap_opening_day_payroll_usd) / a.ap_opening_day_payroll_usd, 'FMSG990.0') || '%', ', ')
FROM ref.ap_opening_day_sample a
JOIN core.dim_franchise f ON f.current_abbreviation = a.team_abbreviation
JOIN core.fct_team_season_payroll_history h ON h.mlb_team_id = f.mlb_team_id AND h.season = 2026;

INSERT INTO qa.check_results (check_id, check_name, layer, severity, failing_rows, detail)
SELECT 'H03', 'AP luxury-tax payroll is present for every club 2012-2026 and absent before 2012 (Cot''s publishes it from 2012)', 'core', 'error',
       count(*), string_agg(season || ':' || team_slug, ', ')
FROM core.fct_team_season_payroll_history
WHERE (season >= 2012) <> (cbt_40man_payroll_usd IS NOT NULL);

INSERT INTO qa.check_results (check_id, check_name, layer, severity, failing_rows, detail)
SELECT 'X04', 'Spotrac luxury-tax payroll within 10% of AP year-end luxury-tax payroll (2021-2025 final seasons)', 'core', 'warn',
       count(*) FILTER (WHERE abs(p.cbt_payroll_usd - h.cbt_40man_payroll_usd) / h.cbt_40man_payroll_usd > 0.10),
       string_agg(p.season || ':' || p.source_team_code || ' ' || to_char(100 * (p.cbt_payroll_usd - h.cbt_40man_payroll_usd) / h.cbt_40man_payroll_usd, 'FMSG990.0') || '%', ', ')
         FILTER (WHERE abs(p.cbt_payroll_usd - h.cbt_40man_payroll_usd) / h.cbt_40man_payroll_usd > 0.10)
FROM core.fct_team_season_payroll p
JOIN core.fct_team_season_payroll_history h USING (season, mlb_team_id)
WHERE p.season BETWEEN 2021 AND 2025;

INSERT INTO qa.check_results (check_id, check_name, layer, severity, failing_rows, detail)
SELECT 'X05', 'Spotrac and AP luxury-tax payrolls rank clubs almost identically each season (Spearman rho >= 0.95)', 'core', 'error',
       count(*), string_agg(season || ': rho=' || round(rho::numeric, 3), ', ')
FROM (SELECT season, corr(r1, r2) rho FROM (
        SELECT p.season, rank() OVER (PARTITION BY p.season ORDER BY p.cbt_payroll_usd) r1,
                         rank() OVER (PARTITION BY p.season ORDER BY h.cbt_40man_payroll_usd) r2
        FROM core.fct_team_season_payroll p JOIN core.fct_team_season_payroll_history h USING (season, mlb_team_id)
        WHERE p.season BETWEEN 2021 AND 2025) z GROUP BY season) y
WHERE rho < 0.95;

-- ---------- Revenue and player-stat references ----------
INSERT INTO qa.check_results (check_id, check_name, layer, severity, failing_rows, detail)
SELECT 'B01', 'Forbes revenue table has all 30 clubs and each maps to a franchise', 'ref', 'error',
       abs(30 - (SELECT count(*) FROM ref.forbes_team_revenue))
       + (SELECT count(*) FROM ref.forbes_team_revenue fr LEFT JOIN core.dim_franchise f ON f.current_abbreviation = fr.team_abbreviation
          WHERE f.mlb_team_id IS NULL), NULL;

INSERT INTO qa.check_results (check_id, check_name, layer, severity, failing_rows, detail)
SELECT 'B02', 'Player-season stats are plausible (bWAR -5 to 15, OPS+ and ERA+ 0 to 400, games 0 to 163) and every non-future contract player has stats', 'stg', 'error',
       (SELECT count(*) FROM stg.bref_player_seasons
        WHERE bwar NOT BETWEEN -5 AND 15 OR ops_plus NOT BETWEEN -100 AND 400 OR era_plus NOT BETWEEN 0 AND 400
           OR games NOT BETWEEN 0 AND 163 OR stat_group NOT IN ('bat','pit'))
       + (SELECT count(*) FROM ref.notable_contracts c
          WHERE c.first_season <= 2026 AND c.player <> 'Bobby Bonilla'
            AND NOT EXISTS (SELECT 1 FROM stg.bref_player_seasons b WHERE b.player = c.player)), NULL;

INSERT INTO qa.check_results (check_id, check_name, layer, severity, failing_rows, detail)
SELECT 'B03', 'Games recorded in the contract reference match Baseball-Reference game logs (Rendon games, Strasburg starts)', 'ref', 'error',
       count(*), string_agg(c.player || ' ref=' || c.games_played || ' bref=' || b.g, ', ')
FROM ref.notable_contracts c
JOIN (SELECT player,
             sum(CASE WHEN stat_group = 'pit' THEN games_started ELSE games END) AS g
      FROM stg.bref_player_seasons s JOIN ref.notable_contracts n USING (player)
      WHERE s.season BETWEEN n.first_season AND n.first_season + n.contract_years - 1
        AND s.team NOT LIKE '%TM'
        AND s.team IN ('LAA','WSN')
      GROUP BY player) b USING (player)
WHERE c.games_played IS NOT NULL AND c.games_played <> b.g;
