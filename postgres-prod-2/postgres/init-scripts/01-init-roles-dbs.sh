#!/bin/bash
# Runs ONCE, on first start with an EMPTY data directory (docker-entrypoint-initdb.d).
# Creates one role + one database per app. Passwords come from the container
# environment (the .env file), never from this file:
#     LINKWARDEN_DB_PASSWORD, DOCKHAND_DB_PASSWORD, N8N_DB_PASSWORD, SCANOPY_DB_PASSWORD,
#     PAPERLESS_DB_PASSWORD, SEMAPHORE_DB_PASSWORD, AUTHENTIK_DB_PASSWORD, INFISICAL_DB_PASSWORD
# Each value is either the plaintext password the app already uses, or a pre-hashed
# SCRAM-SHA-256$... verifier. Hashes contain '$', so single-quote them in .env.
#
# Runs in a subshell so that a failure aborts the init (and the container start)
# whether the entrypoint executes or sources this file.
(
  set -euo pipefail

  # app:connection_limit   -- verify limits against prod-1:
  #   SELECT rolname, rolconnlimit FROM pg_roles WHERE rolcanlogin;
  APPS="linkwarden:20 dockhand:20 scanopy:30 paperless:60 semaphore:30 authentik:40 infisical:20"

  for entry in $APPS; do
    app="${entry%%:*}"
    limit="${entry##*:}"
    var="$(printf '%s' "$app" | tr '[:lower:]' '[:upper:]')_DB_PASSWORD"
    pw="${!var:?$var is not set - add it to the .env file}"

    echo "init: creating role and database '$app' (connection limit $limit)"
    psql -v ON_ERROR_STOP=1 --username "$POSTGRES_USER" --no-password --no-psqlrc \
         --dbname postgres -v app="$app" -v pw="$pw" -v lim="$limit" <<'SQL'
CREATE ROLE :"app" LOGIN PASSWORD :'pw' CONNECTION LIMIT :lim;
CREATE DATABASE :"app" OWNER :"app";
REVOKE ALL ON DATABASE :"app" FROM PUBLIC;
SQL
  done
)