-- 02_staging.sql
-- Parse and type the raw payloads. Every view here is 1:1 with a source grain.

-- Helper: '$1,234' -> 1234 ; '-$5' -> -5 ; '-' or '' -> 0 (Spotrac uses '-' for "none")
CREATE OR REPLACE FUNCTION stg.parse_usd(p text) RETURNS numeric
LANGUAGE sql IMMUTABLE AS $$
    SELECT CASE
             WHEN p IS NULL OR btrim(p) IN ('', '-') THEN 0
             ELSE regexp_replace(btrim(p), '[$,]', '', 'g')::numeric
           END
$$;

-- Spotrac CBT payroll: one row per team-season.
-- Column positions differ by season (2026 adds a "Space" column), so we look up
-- each field by header name instead of hard-coding positions.
CREATE VIEW stg.spotrac_cbt_payroll AS
WITH files AS (
    SELECT source_file,
           substring(source_file FROM '(\d{4})')::int AS season
    FROM raw.spotrac_cbt_lines
    GROUP BY source_file
),
headers AS (
    SELECT l.source_file,
           string_to_array(btrim(l.line_text, '|'), '|') AS hdr
    FROM raw.spotrac_cbt_lines l
    WHERE l.line_text LIKE '|Rank|Team|%'
),
rows AS (
    SELECT l.source_file, l.line_no,
           string_to_array(btrim(l.line_text, '|'), '|') AS c
    FROM raw.spotrac_cbt_lines l
    WHERE l.line_text ~ '^\|\d+\|'
)
SELECT f.season,
       r.line_no                                                        AS source_line_no,
       split_part(r.c[array_position(h.hdr, 'Team')], ' ', 1)           AS source_team_code,
       r.c[array_position(h.hdr, 'Rank')]::int                          AS spotrac_rank,
       split_part(r.c[array_position(h.hdr, 'Record')], '-', 1)::int    AS spotrac_wins,
       split_part(r.c[array_position(h.hdr, 'Record')], '-', 2)::int    AS spotrac_losses,
       r.c[array_position(h.hdr, 'Status')]                             AS cbt_status,
       stg.parse_usd(r.c[array_position(h.hdr, 'Tax Payroll')])         AS cbt_payroll_usd,
       stg.parse_usd(r.c[array_position(h.hdr, 'Tax Bill Estimated')])  AS est_tax_bill_usd,
       stg.parse_usd(r.c[array_position(h.hdr, 'Active')])              AS active_usd,
       stg.parse_usd(r.c[array_position(h.hdr, 'Injured')])             AS injured_usd,
       stg.parse_usd(r.c[array_position(h.hdr, 'Retained')])            AS retained_usd,
       stg.parse_usd(r.c[array_position(h.hdr, 'Minor')])               AS minor_usd,
       r.source_file
FROM rows r
JOIN headers h USING (source_file)
JOIN files   f USING (source_file);

-- MLB standings: one row per team-season (regular season).
CREATE VIEW stg.mlb_standings AS
SELECT (tr->>'season')::int                    AS season,
       (tr->'team'->>'id')::int                AS mlb_team_id,
       tr->'team'->>'abbreviation'             AS team_abbreviation,
       tr->'team'->>'name'                     AS team_name,
       tr->'team'->'league'->>'name'           AS league_name,
       tr->'team'->'division'->>'name'         AS division_name,
       (tr->>'wins')::int                      AS wins,
       (tr->>'losses')::int                    AS losses,
       (tr->>'gamesPlayed')::int               AS games_played,
       (tr->>'runsScored')::int                AS runs_scored,
       (tr->>'runsAllowed')::int               AS runs_allowed,
       (tr->>'runDifferential')::int           AS run_differential,
       (tr->>'divisionRank')::int              AS division_rank,
       COALESCE((tr->>'divisionChamp')::boolean, false) AS division_champ,
       d.source_file
FROM raw.mlb_api_docs d
CROSS JOIN LATERAL jsonb_array_elements(d.doc->'records')     rec
CROSS JOIN LATERAL jsonb_array_elements(rec->'teamRecords')   tr
WHERE d.source_file LIKE 'mlb_standings_%';

-- MLB postseason: one row per team per completed postseason game.
-- The schedule can list a game more than once (suspended/resumed), so dedupe on game_pk.
CREATE VIEW stg.mlb_postseason_team_games AS
WITH games AS (
    SELECT DISTINCT ON ((g->>'gamePk')::bigint)
           substring(d.source_file FROM '(\d{4})')::int AS season,
           (g->>'gamePk')::bigint                       AS game_pk,
           g->>'gameType'                               AS game_type,
           g->>'seriesDescription'                      AS series_description,
           g
    FROM raw.mlb_api_docs d
    CROSS JOIN LATERAL jsonb_array_elements(d.doc->'dates')  dt
    CROSS JOIN LATERAL jsonb_array_elements(dt->'games')     g
    WHERE d.source_file LIKE 'mlb_postseason_%'
      AND g->'status'->>'abstractGameState' = 'Final'
    ORDER BY (g->>'gamePk')::bigint, g->>'gameDate' DESC
)
SELECT season, game_pk, game_type, series_description,
       (side.value->'team'->>'id')::int                    AS mlb_team_id,
       COALESCE((side.value->>'isWinner')::boolean, false) AS is_winner
FROM games
CROSS JOIN LATERAL jsonb_each(g->'teams') side;

-- Cot's club payroll history: one row per club-season, typed.
-- The 2026 year-end figures on Cot's are rounded in-progress estimates (whole millions), so they are flagged.
CREATE VIEW stg.cots_payroll AS
SELECT team_slug,
       season::int                                       AS season,
       NULLIF(opening_day_payroll, '')::numeric          AS opening_day_payroll_usd,
       NULLIF(opening_day_rank, '')::int                 AS opening_day_rank,
       NULLIF(year_end_40man_payroll, '')::numeric       AS year_end_40man_payroll_usd,
       NULLIF(cbt_40man_payroll, '')::numeric            AS cbt_40man_payroll_usd,
       NULLIF(cbt_40man_rank, '')::int                   AS cbt_40man_rank,
       (season::int = 2026)                              AS year_end_is_provisional,
       source_url
FROM raw.cots_payroll;

-- Baseball-Reference player seasons, typed. Innings use baseball notation (85.2 = 85 and 2/3).
CREATE VIEW stg.bref_player_seasons AS
SELECT player,
       season::int                                       AS season,
       stat_group,
       team,
       NULLIF(bwar, '')::numeric                         AS bwar,
       NULLIF(games, '')::int                            AS games,
       NULLIF(games_started, '')::int                    AS games_started,
       NULLIF(pa, '')::int                               AS pa,
       CASE WHEN NULLIF(ip, '') IS NULL THEN NULL
            ELSE trunc(ip::numeric) + (ip::numeric - trunc(ip::numeric)) * 10 / 3 END AS ip,
       NULLIF(ops, '')::numeric                          AS ops,
       NULLIF(ops_plus, '')::int                         AS ops_plus,
       NULLIF(era, '')::numeric                          AS era,
       NULLIF(era_plus, '')::int                         AS era_plus,
       NULLIF(whip, '')::numeric                         AS whip,
       source_url
FROM raw.bref_player_seasons;
