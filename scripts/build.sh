#!/usr/bin/env bash
# Rebuild the warehouse from raw files, run data-quality checks, run analyses,
# and export results to outputs/. Uses standard PG* env vars (PGDATABASE etc.).
set -euo pipefail
cd "$(dirname "$0")/.."
DB="${PGDATABASE:-mlb_cba}"
PSQL=(psql -X -q -v ON_ERROR_STOP=1 -d "$DB")

echo "==> verify frozen raw and reference files (data/SHA256SUMS)"
sha256sum --quiet -c data/SHA256SUMS

echo "==> schemas and raw tables"
"${PSQL[@]}" -f sql/00_schemas.sql -f sql/01_raw_tables.sql

echo "==> load raw: Spotrac CBT extracts (one row per line)"
for f in data/raw/spotrac_cbt_payroll_*.md; do
  name=$(basename "$f")
  awk -v n="$name" 'BEGIN{OFS="\t"} {gsub(/\\/,"\\\\"); print n, NR, $0}' "$f" \
    | "${PSQL[@]}" -c "\copy raw.spotrac_cbt_lines(source_file, line_no, line_text) FROM STDIN"
done

echo "==> load raw: MLB Stats API JSON documents"
for f in data/raw/mlb_*.json; do
  name=$(basename "$f")
  # CSV mode with control-char quote/delimiter so JSON is loaded byte-for-byte.
  python3 -c "import json,sys; print(sys.argv[1] + '\x02' + json.dumps(json.load(open(sys.argv[2]))))" "$name" "$f" \
    | "${PSQL[@]}" -c "\copy raw.mlb_api_docs(source_file, doc) FROM STDIN WITH (FORMAT csv, DELIMITER E'\x02', QUOTE E'\x01')"
done

echo "==> load reference tables"
"${PSQL[@]}" <<SQL
\copy ref.team_code_crosswalk FROM 'data/reference/team_code_crosswalk.csv' WITH (FORMAT csv, HEADER)
\copy ref.cbt_threshold       FROM 'data/reference/cbt_thresholds.csv'      WITH (FORMAT csv, HEADER)
\copy ref.cba_proposal        FROM 'data/reference/cba_proposals.csv'       WITH (FORMAT csv, HEADER)
\copy ref.mlb_reported_impact FROM 'data/reference/mlb_reported_impact.csv' WITH (FORMAT csv, HEADER)
\copy ref.mlb_reported_clubs  FROM 'data/reference/mlb_reported_floor_clubs.csv' WITH (FORMAT csv, HEADER)
\copy ref.notable_contracts   FROM 'data/reference/notable_contracts.csv'   WITH (FORMAT csv, HEADER)
\copy ref.forbes_team_revenue FROM 'data/reference/forbes_team_revenue_2025.csv' WITH (FORMAT csv, HEADER)
\copy ref.ap_opening_day_sample FROM 'data/reference/ap_opening_day_2026_sample.csv' WITH (FORMAT csv, HEADER)
\copy ref.dollars_per_war     FROM 'data/reference/dollars_per_war.csv'     WITH (FORMAT csv, HEADER)
\copy raw.cots_payroll (team_slug, season, opening_day_payroll, opening_day_rank, year_end_40man_payroll, year_end_40man_rank, cbt_40man_payroll, cbt_40man_rank, source_url) FROM 'data/raw/cots_payrolls_2006_2026.csv' WITH (FORMAT csv, HEADER)
\copy raw.bref_player_seasons (player, season, stat_group, team, bwar, games, games_started, pa, ip, ops, ops_plus, era, era_plus, whip, source_url) FROM 'data/raw/bref_player_seasons.csv' WITH (FORMAT csv, HEADER)
SQL

echo "==> staging, core model, marts"
"${PSQL[@]}" -f sql/02_staging.sql -f sql/03_core_model.sql -f sql/04_marts.sql

echo "==> data-quality checks"
"${PSQL[@]}" -f sql/tests/data_quality_checks.sql
"${PSQL[@]}" -c "\copy (SELECT * FROM qa.check_results ORDER BY check_id) TO 'outputs/qa_check_results.csv' WITH (FORMAT csv, HEADER)"
"${PSQL[@]}" -P pager=off -c "SELECT check_id, severity, status, failing_rows, check_name FROM qa.check_results ORDER BY check_id"
FAILS=$("${PSQL[@]}" -tA -c "SELECT count(*) FROM qa.check_results WHERE status = 'FAIL' AND severity = 'error'")
if [ "$FAILS" != "0" ]; then echo "!! $FAILS blocking data-quality check(s) failed"; exit 1; fi

echo "==> analyses (each file writes one CSV to outputs/)"
for f in sql/analysis/*.sql; do
  out="outputs/$(basename "$f" .sql).csv"
  q=$(sed -e 's/--.*$//' "$f" | tr '\n' ' ' | sed -e 's/;[[:space:]]*$//')
  "${PSQL[@]}" -c "\copy ($q) TO '$out.tmp' WITH (FORMAT csv, HEADER)" || { rm -f "$out.tmp"; echo "!! $f failed"; exit 1; }
  mv "$out.tmp" "$out"
  echo "   wrote $out"
done
echo "==> done"
