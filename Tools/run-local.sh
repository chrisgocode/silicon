#!/bin/bash
# Run an isolated PostgreSQL cluster for this project. No system service or default DB needed.
set -euo pipefail
cd "$(dirname "$0")/.."
for dir in /opt/homebrew/opt/postgresql@17/bin /usr/local/opt/postgresql@17/bin /Applications/Postgres.app/Contents/Versions/latest/bin; do
    if [[ -x "$dir/initdb" ]]; then PATH="$dir:$PATH"; break; fi
done
if ! command -v initdb >/dev/null; then
    echo 'Install PostgreSQL 17 tools first. On a Homebrew Mac use brew install postgresql@17.' >&2
    exit 1
fi
umask 077
export PGHOST=127.0.0.1 PGPORT=55437 PGUSER=silicon PGDATABASE=silicon
base="$PWD/.silicon-local"
if [[ "${1:-}" = --test ]]; then
    base=$(mktemp -d)
    echo "Disposable cluster for integration tests at $base"
fi
mkdir -p "$base"
if [[ ! -f "$base/password" ]]; then
    openssl rand -hex 24 > "$base/password"
fi
export PGPASSWORD="$(cat "$base/password")"
if [[ ! -f "$base/db/PG_VERSION" ]]; then
    initdb --username=silicon --pwfile="$base/password" -A scram-sha-256 -D "$base/db" >/dev/null
fi
swift build --package-path Server
pg_ctl -D "$base/db" -l "$base/database.log" -o "-h 127.0.0.1 -p $PGPORT -k /tmp" -w start
cleanup(){
    pg_ctl -D "$base/db" -m fast -w stop
}
trap cleanup EXIT
if [[ "$(psql -XAt -d postgres -c "SELECT 1 FROM pg_database WHERE datname='silicon'")" != 1 ]]; then
    createdb silicon
fi
psql -X -v ON_ERROR_STOP=1 -f Server/Database/001_init.sql
SILICON_LOCAL=1 "$(swift build --package-path Server --show-bin-path)/SiliconServer"
