-- 03_core_model.sql
-- Conformed dimensional model. Materialized as tables so keys and constraints are enforced.

-- Franchise dimension. Keyed on MLB's stable team id, so Oakland -> Athletics (2025) stays one franchise.
CREATE TABLE core.dim_franchise AS
SELECT DISTINCT ON (mlb_team_id)
       mlb_team_id,
       team_abbreviation AS current_abbreviation,
       team_name         AS current_team_name,
       league_name,
       division_name
FROM stg.mlb_standings
ORDER BY mlb_team_id, season DESC;
ALTER TABLE core.dim_franchise ADD PRIMARY KEY (mlb_team_id);

-- Season dimension.
-- 2020 was a 60-game season with prorated salaries and prorated luxury tax, so it is flagged.
CREATE TABLE core.dim_season AS
SELECT t.season,
       t.cbt_threshold_usd,
       CASE WHEN t.season = 2020 THEN 60 ELSE 162 END AS scheduled_games,
       (t.season = 2020)                              AS is_short_season,
       CASE WHEN t.season <= 2011 THEN 8 WHEN t.season <= 2019 THEN 10
            WHEN t.season = 2020 THEN 16 WHEN t.season = 2021 THEN 10 ELSE 12 END AS postseason_clubs
FROM ref.cbt_threshold t;
ALTER TABLE core.dim_season ADD PRIMARY KEY (season);

-- Payroll fact: one row per franchise-season, CBT (luxury-tax) payroll basis.
CREATE TABLE core.fct_team_season_payroll AS
SELECT p.season,
       x.mlb_team_id,
       p.source_team_code,
       p.cbt_payroll_usd,
       p.est_tax_bill_usd,
       p.cbt_status,
       p.active_usd, p.injured_usd, p.retained_usd, p.minor_usd,
       p.spotrac_wins, p.spotrac_losses
FROM stg.spotrac_cbt_payroll p
JOIN ref.team_code_crosswalk x
  ON x.source_system    = 'spotrac'
 AND x.source_team_code = p.source_team_code
 AND p.season BETWEEN x.valid_from_season AND x.valid_to_season;
ALTER TABLE core.fct_team_season_payroll
  ADD PRIMARY KEY (season, mlb_team_id),
  ADD FOREIGN KEY (season)      REFERENCES core.dim_season,
  ADD FOREIGN KEY (mlb_team_id) REFERENCES core.dim_franchise,
  ADD CHECK (cbt_payroll_usd > 0);

-- Results fact: regular season + deepest postseason round reached.
CREATE TABLE core.fct_team_season_results AS
WITH post AS (
    SELECT season, mlb_team_id,
           max(CASE game_type WHEN 'F' THEN 1 WHEN 'D' THEN 2 WHEN 'L' THEN 3 WHEN 'W' THEN 4 END) AS deepest_round,
           count(*) FILTER (WHERE game_type = 'W' AND is_winner)                                AS ws_game_wins
    FROM stg.mlb_postseason_team_games
    GROUP BY season, mlb_team_id
)
SELECT s.season,
       s.mlb_team_id,
       s.team_abbreviation,
       s.league_name,
       s.division_name,
       s.wins, s.losses, s.games_played,
       s.runs_scored, s.runs_allowed, s.run_differential,
       s.division_rank, s.division_champ,
       (p.mlb_team_id IS NOT NULL)          AS made_postseason,
       CASE COALESCE(p.deepest_round, 0)
            WHEN 0 THEN 'Missed'
            WHEN 1 THEN 'Wild Card Series'
            WHEN 2 THEN 'Division Series'
            WHEN 3 THEN 'LCS'
            WHEN 4 THEN 'World Series'
       END                                   AS postseason_exit,
       COALESCE(p.ws_game_wins, 0) = 4       AS won_world_series
FROM stg.mlb_standings s
LEFT JOIN post p USING (season, mlb_team_id);
ALTER TABLE core.fct_team_season_results
  ADD PRIMARY KEY (season, mlb_team_id),
  ADD FOREIGN KEY (season)      REFERENCES core.dim_season,
  ADD FOREIGN KEY (mlb_team_id) REFERENCES core.dim_franchise,
  ADD CHECK (wins >= 0 AND losses >= 0);

-- Long-run payroll fact (Cot's Baseball Contracts), 2006-2026. Three bases per club-season:
--   opening_day_payroll_usd : set before games are played (no reverse causality from in-season moves)
--   year_end_40man_payroll  : AP year-end actual payroll
--   cbt_40man_payroll_usd   : AP year-end luxury-tax payroll (MLB's official basis), 2012 onward
CREATE TABLE core.fct_team_season_payroll_history AS
SELECT c.season,
       x.mlb_team_id,
       c.team_slug,
       c.opening_day_payroll_usd,
       c.opening_day_rank,
       c.year_end_40man_payroll_usd,
       c.cbt_40man_payroll_usd,
       c.cbt_40man_rank,
       c.year_end_is_provisional,
       c.source_url
FROM stg.cots_payroll c
JOIN ref.team_code_crosswalk x
  ON x.source_system    = 'cots'
 AND x.source_team_code = c.team_slug
 AND c.season BETWEEN x.valid_from_season AND x.valid_to_season
WHERE c.season >= 2006;
ALTER TABLE core.fct_team_season_payroll_history
  ADD PRIMARY KEY (season, mlb_team_id),
  ADD FOREIGN KEY (season)      REFERENCES core.dim_season,
  ADD FOREIGN KEY (mlb_team_id) REFERENCES core.dim_franchise,
  ADD CHECK (opening_day_payroll_usd > 0);
