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
#
# How it works: the script never talks to Postgres itself. load_sql() prints
# one long SQL/psql script to stdout, and the bottom of this file pipes that
# text into a single psql session.

# Strict mode: -e exits on the first failing command, -u treats unset variables
# as errors, and -o pipefail makes a pipeline fail if any part of it fails (so
# a psql error at the bottom is not hidden by the pipe).
set -euo pipefail

# set working directory to folder script is in. 
# psql runs the \copy programs from here, so data/ resolves
cd "$(dirname "$0")"

# The first argument (--dry-run, --print or nothing). ${1:-} gives "" when no
# argument was passed, which set -u would otherwise reject.
mode=${1:-}

# enable nullglob. A glob with no matches expands to "", so an empty data/ gives empty arrays. 
# nullglob catches this and outputs nothing instead.
shopt -s nullglob

# Bash arrays of every matching CSV path, one element per file, e.g.
# data/Kelmarsh_SCADA_2017_3083/Turbine_Data_Kelmarsh_1_2017-01-01_-_2018-01-01_228.csv
scada_files=(data/Kelmarsh_SCADA_*/Turbine_Data_Kelmarsh_*.csv)
status_files=(data/Kelmarsh_SCADA_*/Status_Kelmarsh_*.csv)

# ${#array[@]} is the element count; (( )) evaluates it as arithmetic.
# Stop with an error (>&2 converts stdout to stderror) if either kind of file is missing.
if ((${#scada_files[@]} == 0 || ${#status_files[@]} == 0)); then
  echo "No Kelmarsh CSVs found under db/kelmarsh-dashboard/data/Kelmarsh_SCADA_*/" >&2
  exit 1
fi

# "…/Turbine_Data_Kelmarsh_3_2017-…csv" -> 3
# basename strips leading dir path, leaving just the file names; 
# =~ matches a regex and stores the capture group
# ([0-9]+) in BASH_REMATCH[1], which is echoed only if the match succeeded.
turbine_number() {
  [[ $(basename "$1") =~ _Kelmarsh_([0-9]+)_ ]] && echo "${BASH_REMATCH[1]}"
}

# Prints the whole load script. Nothing here runs SQL; it only writes text.
load_sql() {
  # <<'SQL' … SQL is a heredoc: everything up to the closing SQL line is
  # printed as is. The quotes around 'SQL' turn off $variable expansion, so
  # the text reaches psql exactly as written (comments inside must be SQL --).
  cat <<'SQL'
-- The files' timestamps are UTC; text is read in the session's time zone.
SET TIME ZONE 'UTC';

-- Staging tables: \copy fills these, then plain SQL moves the rows across.
-- ON COMMIT DROP removes them when the transaction ends.
-- LIKE copies scada_10min's columns (names, types, order) but no data.
CREATE TEMP TABLE stage_scada (LIKE scada_10min) ON COMMIT DROP;
-- end_ts is text because the files write "-" when an event has no end.
-- turbine_id is not in the files; it is filled in after each \copy below.
CREATE TEMP TABLE stage_status (
  turbine_id smallint, start_ts timestamptz, end_ts text,
  duration text, status text, code integer, message text, comment text,
  service_contract_category text, iec_category text
) ON COMMIT DROP;
SQL

  # Turbine data: skip the 10 comment/header lines, keep 10 of the 299 fields
  # (in file order), prefix the turbine number, and turn NaN into NULL.
  # Each file becomes one psql \copy line (written with \\ because this is a
  # double-quoted bash string). \copy runs on this machine, not the server:
  #   FROM PROGRAM '…'  psql runs this shell pipeline and reads its output
  #   tail -n +11       start at line 11, i.e. skip the 9 "#" lines + header
  #   cut -d, -f…       keep only those comma-separated fields, in that order
  #   sed s/^/$t,/      put "<turbine number>," at the start of every line
  #   FORMAT csv        parse the result as CSV into the 11 listed columns
  #   NULL 'NaN'        store the file's NaN cells as SQL NULL
  for f in "${scada_files[@]}"; do
    t=$(turbine_number "$f")
    echo "\\copy stage_scada (turbine_id, ts, wind_speed, energy_export, energy_import, lost_production_to_downtime, lost_production_to_performance, lost_production_total, power, potential_power_default, data_availability) FROM PROGRAM 'tail -n +11 \"$f\" | cut -d, -f1,2,28,30,42,43,44,62,63,224 | sed s/^/$t,/' WITH (FORMAT csv, NULL 'NaN')"
  done

  # Status files: skip the 9 comment lines and the header; blank cells -> NULL.
  # These files have no turbine column, so the rows land with turbine_id NULL.
  # The UPDATE straight after tags them with this file's turbine number. Rows
  # from earlier files are already tagged, so only the new rows match.
  for f in "${status_files[@]}"; do
    t=$(turbine_number "$f")
    echo "\\copy stage_status (start_ts, end_ts, duration, status, code, message, comment, service_contract_category, iec_category) FROM PROGRAM 'tail -n +11 \"$f\"' WITH (FORMAT csv)"
    echo "UPDATE stage_status SET turbine_id = $t WHERE turbine_id IS NULL;"
  done

  cat <<'SQL'
-- Move the 10-minute readings into the real table. stage_scada has the same
-- column order (LIKE), so SELECT * lines up. Readings already loaded by an
-- earlier run hit the (turbine_id, ts) key and are skipped.
INSERT INTO scada_10min
SELECT * FROM stage_scada
ON CONFLICT (turbine_id, ts) DO NOTHING;

-- Build the code -> message lookup. DISTINCT ON (code) keeps only the first
-- row per code (ORDER BY must start with the DISTINCT ON columns). One row
-- per code matters: ON CONFLICT DO UPDATE fails if one INSERT touches the
-- same key twice. An existing code gets its message refreshed (EXCLUDED is
-- the row that was about to be inserted).
INSERT INTO status_codes (code, message)
SELECT DISTINCT ON (code) code, message
FROM stage_status
ORDER BY code
ON CONFLICT (code) DO UPDATE SET message = EXCLUDED.message;

-- The export repeats some events; keep one row per key, the latest-ending one.
-- NULLIF(end_ts, '-') turns "-" into NULL before the cast to timestamptz, and
-- status / iec_category are cast to their enum types (from 001_enum_types).
-- DESC NULLS LAST sorts the latest end first and open-ended (NULL) events
-- last, and DISTINCT ON keeps that first row. Re-loaded events are updated
-- in place, so an event that has since ended gets its end_ts.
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

-- \i is psql's "include": it runs refresh_scada_daily.sql (from this folder,
-- thanks to the cd above) inside the same transaction to rebuild scada_daily.
\i refresh_scada_daily.sql

-- Print one row of table sizes, so a run (or --dry-run) shows what it did.
SELECT
  (SELECT count(*) FROM scada_10min)   AS scada_10min,
  (SELECT count(*) FROM status_codes)  AS status_codes,
  (SELECT count(*) FROM status_events) AS status_events,
  (SELECT count(*) FROM scada_daily)   AS scada_daily;
SQL
}

# --print: show the generated script and stop, without touching a database.
if [[ $mode == --print ]]; then
  load_sql
  exit 0
fi

# The connection string comes from the environment (the npm script supplies
# it). ${VAR:-} reads it safely under set -u; -z tests for an empty string.
if [[ -z ${KELMARSH_POSTGRES_URL:-} ]]; then
  echo "KELMARSH_POSTGRES_URL is not set. Run this through: npm run db:kelmarsh:load" >&2
  exit 1
fi

# How the transaction ends: COMMIT keeps the changes, ROLLBACK (for --dry-run)
# throws them away after the row counts have been printed.
finish=COMMIT
[[ $mode == --dry-run ]] && finish=ROLLBACK

# { … } groups the three outputs into one stream: BEGIN, the load script,
# then COMMIT or ROLLBACK. That stream is piped into psql as its input.
#   -X                  ignore ~/.psqlrc, so personal settings can't interfere
#   -q                  quiet: no "COPY 52560"-style status lines
#   -v ON_ERROR_STOP=1  stop at the first error and exit non-zero; the open
#                       transaction is never committed, so nothing is saved
{
  echo "BEGIN;"
  load_sql
  echo "$finish;"
} | psql "$KELMARSH_POSTGRES_URL" -X -q -v ON_ERROR_STOP=1
# Only reached if psql succeeded (set -e plus pipefail exit on failure).
echo "Kelmarsh data load finished ($finish)."
