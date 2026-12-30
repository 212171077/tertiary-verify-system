#!/bin/sh
set -eu
# Executed once by the official MySQL image in the disposable database.
case "${TV_E2E_RUN_ID:-}" in
  ''|*[!a-z0-9-]*) echo 'Invalid E2E run ID' >&2; exit 1;;
esac
[ "$MYSQL_DATABASE" = tertiary_verify_e2e ]
mysql --protocol=socket -uroot -p"$MYSQL_ROOT_PASSWORD" "$MYSQL_DATABASE" <<SQL
CREATE TABLE e2e_guard (run_id VARCHAR(80) NOT NULL PRIMARY KEY);
INSERT INTO e2e_guard VALUES ('$TV_E2E_RUN_ID');
CREATE USER 'tv_e2e_reader'@'%' IDENTIFIED BY 'tv_e2e_reader_only';
GRANT SELECT ON tertiary_verify_e2e.* TO 'tv_e2e_reader'@'%';
SQL
