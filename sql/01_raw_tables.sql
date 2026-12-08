-- 01_raw_tables.sql
-- Raw layer keeps source payloads exactly as received. No parsing, no typing.

-- One row per line of each Spotrac CBT extract (markdown table as published).
CREATE TABLE raw.spotrac_cbt_lines (
    source_file  text        NOT NULL,
    line_no      integer     NOT NULL,
    line_text    text        NOT NULL,
    loaded_at    timestamptz NOT NULL DEFAULT now(),
    PRIMARY KEY (source_file, line_no)
);

-- One row per MLB Stats API response document (standings, postseason schedule, teams).
CREATE TABLE raw.mlb_api_docs (
    source_file  text        PRIMARY KEY,
    doc          jsonb       NOT NULL,
    loaded_at    timestamptz NOT NULL DEFAULT now()
);

-- Curated reference tables (loaded from data/reference/*.csv)
CREATE TABLE ref.team_code_crosswalk (
    source_system      text    NOT NULL,
    source_team_code   text    NOT NULL,
    mlb_team_id        integer NOT NULL,
    valid_from_season  integer NOT NULL,
    valid_to_season    integer NOT NULL,
    PRIMARY KEY (source_system, source_team_code, valid_from_season),
    CHECK (valid_to_season >= valid_from_season)
);

CREATE TABLE ref.cbt_threshold (
    season            integer PRIMARY KEY,
    cbt_threshold_usd numeric(14,0) NOT NULL CHECK (cbt_threshold_usd > 0),
    source_url        text NOT NULL
);

CREATE TABLE ref.cba_proposal (
    proposal_id                 text PRIMARY KEY,
    proposal_date               date NOT NULL,
    effective_season            integer NOT NULL,
    cap_usd                     numeric(14,0) NOT NULL,
    floor_usd                   numeric(14,0) NOT NULL,
    floor_min_single_season_pct numeric(4,2),
    floor_window_seasons        integer,
    payroll_basis               text NOT NULL,
    source_url                  text NOT NULL,
    CHECK (cap_usd > floor_usd)
);

CREATE TABLE ref.mlb_reported_impact (
    proposal_id       text REFERENCES ref.cba_proposal,
    side              text CHECK (side IN ('floor','cap')),
    club_count        integer NOT NULL,
    total_change_usd  numeric(14,0) NOT NULL,
    basis             text NOT NULL,
    source_url        text NOT NULL,
    PRIMARY KEY (proposal_id, side)
);

CREATE TABLE ref.mlb_reported_clubs (
    proposal_id            text REFERENCES ref.cba_proposal,
    side                   text CHECK (side IN ('floor','cap')),
    mlb_team_abbreviation  text NOT NULL,
    source_url             text NOT NULL,
    PRIMARY KEY (proposal_id, side, mlb_team_abbreviation)
);

-- Notable contracts used to show how deferred salary and long guarantees create risk.
-- Curated from reporting (AP, ESPN, FanGraphs, MLB.com and others); every row carries its source URL.
CREATE TABLE ref.notable_contracts (
    player                text PRIMARY KEY,
    club                  text NOT NULL,
    first_season          int  NOT NULL,
    contract_years        int  NOT NULL CHECK (contract_years > 0),
    total_usd             numeric NOT NULL CHECK (total_usd > 0),
    deferred_usd          numeric NOT NULL DEFAULT 0 CHECK (deferred_usd >= 0),
    cbt_aav_usd           numeric,          -- reported luxury-tax (present-value) AAV; NULL if not reported
    deferred_paid_from    int,
    deferred_paid_through int,
    category              text NOT NULL CHECK (category IN ('deferral', 'underperformed', 'both')),
    games_played          int,              -- regular-season games (or starts for pitchers) over the contract, where reported
    games_possible        int,
    outcome_note          text NOT NULL,
    source_url            text NOT NULL,
    source_url_2          text
);
