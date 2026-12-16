#!/usr/bin/env bash
# Loads the Kelmarsh CSVs in data/ into scada_10min, status_codes and
# status_events, then rebuilds scada_daily. Apply 001-007 first.
#
#   npm run db:kelmarsh:load               load everything and commit
#   npm run db:kelmarsh:load -- --dry-run  load, print row counts, roll back
#   npm run db:kelmarsh:load -- --print    only print the SQL it would send
#
# Everything runs in one transaction, so a failure leaves the database as it
# was. Re-running is safe: rows already loaded are skipped or updated.
set -euo pipefail
cd "$(dirname "$0")" # psql runs the \copy programs from here, so data/ resolves

mode=${1:-}
shopt -s nullglob
scada_files=(data/Kelmarsh_SCADA_*/Turbine_Data_Kelmarsh_*.csv)
status_files=(data/Kelmarsh_SCADA_*/Status_Kelmarsh_*.csv)
if ((${#scada_files[@]} == 0 || ${#status_files[@]} == 0)); then
  echo "No Kelmarsh CSVs found under db/kelmarsh-dashboard/data/Kelmarsh_SCADA_*/" >&2
  exit 1
fi

# "…/Turbine_Data_Kelmarsh_3_2017-…csv" -> 3
turbine_number() {
  [[ $(basename "$1") =~ _Kelmarsh_([0-9]+)_ ]] && echo "${BASH_REMATCH[1]}"
}

load_sql() {
  cat <<'SQL'
-- The files' timestamps are UTC; text is read in the session's time zone.
SET TIME ZONE 'UTC';

-- Staging tables: \copy fills these, then plain SQL moves the rows across.
-- ON COMMIT DROP removes them when the transaction ends.
CREATE TEMP TABLE stage_scada (LIKE scada_10min) ON COMMIT DROP;
-- end_ts is text because the files write "-" when an event has no end.
CREATE TEMP TABLE stage_status (
  turbine_id smallint, start_ts timestamptz, end_ts text,
  duration text, status text, code integer, message text, comment text,
  service_contract_category text, iec_category text
) ON COMMIT DROP;
SQL

  # Turbine data: skip the 10 comment/header lines, keep 10 of the 299 fields
  # (in file order), prefix the turbine number, and turn NaN into NULL.
  for f in "${scada_files[@]}"; do
    t=$(turbine_number "$f")
    echo "\\copy stage_scada (turbine_id, ts, wind_speed, energy_export, energy_import, lost_production_to_downtime, lost_production_to_performance, lost_production_total, power, potential_power_default, data_availability) FROM PROGRAM 'tail -n +11 \"$f\" | cut -d, -f1,2,28,30,42,43,44,62,63,224 | sed s/^/$t,/' WITH (FORMAT csv, NULL 'NaN')"
  done

  # Status files: skip the 9 comment lines and the header; blank cells -> NULL.
  for f in "${status_files[@]}"; do
    t=$(turbine_number "$f")
    echo "\\copy stage_status (start_ts, end_ts, duration, status, code, message, comment, service_contract_category, iec_category) FROM PROGRAM 'tail -n +11 \"$f\"' WITH (FORMAT csv)"
    echo "UPDATE stage_status SET turbine_id = $t WHERE turbine_id IS NULL;"
  done

  cat <<'SQL'
INSERT INTO scada_10min
SELECT * FROM stage_scada
ON CONFLICT (turbine_id, ts) DO NOTHING;

INSERT INTO status_codes (code, message)
SELECT DISTINCT ON (code) code, message
FROM stage_status
ORDER BY code
ON CONFLICT (code) DO UPDATE SET message = EXCLUDED.message;

-- The export repeats some events; keep one row per key, the latest-ending one.
INSERT INTO status_events (
  turbine_id, start_ts, end_ts, status, code, iec_category, service_contract_category
)
SELECT DISTINCT ON (turbine_id, start_ts, code)
  turbine_id, start_ts, NULLIF(end_ts, '-')::timestamptz, status::status_type,
  code, iec_category::iec_category, service_contract_category
FROM stage_status
ORDER BY turbine_id, start_ts, code, NULLIF(end_ts, '-')::timestamptz DESC NULLS LAST
ON CONFLICT (turbine_id, start_ts, code) DO UPDATE SET
  end_ts                    = EXCLUDED.end_ts,
  status                    = EXCLUDED.status,
  iec_category              = EXCLUDED.iec_category,
  service_contract_category = EXCLUDED.service_contract_category;

\i refresh_scada_daily.sql

SELECT
  (SELECT count(*) FROM scada_10min)   AS scada_10min,
  (SELECT count(*) FROM status_codes)  AS status_codes,
  (SELECT count(*) FROM status_events) AS status_events,
  (SELECT count(*) FROM scada_daily)   AS scada_daily;
SQL
}

if [[ $mode == --print ]]; then
  load_sql
  exit 0
fi

if [[ -z ${KELMARSH_POSTGRES_URL:-} ]]; then
  echo "KELMARSH_POSTGRES_URL is not set. Run this through: npm run db:kelmarsh:load" >&2
  exit 1
fi

finish=COMMIT
[[ $mode == --dry-run ]] && finish=ROLLBACK

{
  echo "BEGIN;"
  load_sql
  echo "$finish;"
} | psql "$KELMARSH_POSTGRES_URL" -X -q -v ON_ERROR_STOP=1
echo "Kelmarsh data load finished ($finish)."
