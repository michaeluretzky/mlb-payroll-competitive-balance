#!/usr/bin/env bash
# Proves the data-quality suite catches real defects. Each case injects one defect inside
# a transaction, re-runs the checks, asserts the expected checks fail, then rolls back.
set -euo pipefail
cd "$(dirname "$0")/.."
DB="${PGDATABASE:-mlb_cba}"
pass=0; fail=0
run_case () {
  local name="$1" mutation="$2" expected="$3"
  got=$(psql -X -q -tA -v ON_ERROR_STOP=1 -d "$DB" 2>/dev/null <<SQL | tail -1
BEGIN;
$mutation
\i sql/tests/data_quality_checks.sql
SELECT coalesce(string_agg(check_id, ',' ORDER BY check_id), '') FROM qa.check_results WHERE status = 'FAIL';
ROLLBACK;
SQL
)
  if [ "$got" = "$expected" ]; then echo "PASS  $name -> caught by [$got]"; pass=$((pass+1));
  else echo "FAIL  $name -> expected [$expected] got [$got]"; fail=$((fail+1)); fi
}
run_case "Baseline (no defect)"                     "SELECT 1;" ""
run_case "Dropped payroll row (MIA 2026)"           "DELETE FROM core.fct_team_season_payroll WHERE season = 2026 AND mlb_team_id = 146;" "C03,C04,C05,C06,C07,X02"
run_case "Wrong win total (STL 2026 +1 win)"        "UPDATE core.fct_team_season_results SET wins = wins + 1 WHERE season = 2026 AND mlb_team_id = 138;" "R01,X01"
run_case "Overlapping code mapping (STL twice in 2026)" "INSERT INTO ref.team_code_crosswalk VALUES ('spotrac', 'STL', 138, 2026, 9999);" "C02"
run_case "Payroll typo moves KC below the floor"    "UPDATE core.fct_team_season_payroll SET cbt_payroll_usd = 179000000 WHERE season = 2026 AND mlb_team_id = 118;" "X02"
run_case "Tax status mislabeled (LAD 2026)"         "UPDATE core.fct_team_season_payroll SET cbt_status = 'Non-Tax' WHERE season = 2026 AND mlb_team_id = 119;" "V02"
run_case "Second champion recorded (NYY 2026)"      "UPDATE core.fct_team_season_results SET won_world_series = true WHERE season = 2026 AND mlb_team_id = 147;" "R04"
run_case "Deferred money above contract total (Ohtani)" "UPDATE ref.notable_contracts SET deferred_usd = 800000000 WHERE player = 'Shohei Ohtani';" "K01"
run_case "Deferral paid before it starts (Betts)"   "UPDATE ref.notable_contracts SET deferred_paid_through = 2030 WHERE player = 'Mookie Betts';" "K02"
echo "mutation tests: $pass passed, $fail failed"
[ "$fail" -eq 0 ]
