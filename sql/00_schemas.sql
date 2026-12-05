-- 00_schemas.sql
-- Layered warehouse: raw (as landed) -> ref (curated reference) -> stg (typed, parsed)
-- -> core (conformed dimensional model) -> mart (analysis-ready) -> qa (test results)
DROP SCHEMA IF EXISTS mart CASCADE;
DROP SCHEMA IF EXISTS core CASCADE;
DROP SCHEMA IF EXISTS stg  CASCADE;
DROP SCHEMA IF EXISTS ref  CASCADE;
DROP SCHEMA IF EXISTS raw  CASCADE;
DROP SCHEMA IF EXISTS qa   CASCADE;
CREATE SCHEMA raw;
CREATE SCHEMA ref;
CREATE SCHEMA stg;
CREATE SCHEMA core;
CREATE SCHEMA mart;
CREATE SCHEMA qa;
