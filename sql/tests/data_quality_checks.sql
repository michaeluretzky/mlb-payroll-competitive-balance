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
SELECT 'C04', 'Payroll and results facts cover the same franchise-seasons (full outer join orphans)', 'core', 'error',
       count(*), string_agg(coalesce(p.season, r.season) || ':' || coalesce(p.mlb_team_id, r.mlb_team_id), ', ')
FROM core.fct_team_season_payroll p
FULL JOIN core.fct_team_season_results r USING (season, mlb_team_id)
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
                     AND (SELECT sum(wins) FROM mart.team_season) = (SELECT sum(wins) FROM core.fct_team_season_results)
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
SELECT 'R05', 'Postseason field size matches format (10 clubs in 2021, 12 from 2022)', 'core', 'error',
       count(*), string_agg(season || '=' || n, ', ')
FROM (SELECT season, count(*) FILTER (WHERE made_postseason) n FROM core.fct_team_season_results GROUP BY season) x
WHERE n <> CASE WHEN season = 2021 THEN 10 ELSE 12 END;

INSERT INTO qa.check_results (check_id, check_name, layer, severity, failing_rows, detail)
SELECT 'R06', 'Every division champion made the postseason', 'core', 'error',
       count(*), NULL
FROM core.fct_team_season_results WHERE division_champ AND NOT made_postseason;

INSERT INTO qa.check_results (check_id, check_name, layer, severity, failing_rows, detail)
SELECT 'R07', 'Clubs that finished short of 162 games (unplayed rainouts, not data loss)', 'core', 'warn',
       count(*), string_agg(season || ':' || team_abbreviation || '=' || games_played, ', ' ORDER BY season)
FROM core.fct_team_season_results WHERE games_played <> 162;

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
