#!/usr/bin/env bash
# Innerscape installer: one question, then everything else.
#
# One line (clones the repository to ~/innerscape, or to INNERSCAPE_HOME):
#   curl -fsSL https://raw.githubusercontent.com/KyaniteLabs/Innerscape/main/install.sh | bash
#
# Or, from a checkout:
#   ./install.sh [--ref <branch|tag|commit>]
#
# --ref pins the clone that the one line makes to one commit; without it the
# repository's default branch is used.
# It asks once where the database is. Enter = a Postgres container it starts and
# keeps (Docker must be running); or paste your own postgresql:// URL. It then
# generates the secret itself, writes apps/backend/.env (mode 0600), installs,
# creates the database schema, starts the server and prints its address. The
# server runs in a session of its own, so it keeps running after the session of
# the terminal that ran this line ends (a logout, a closed tab, an SSH drop);
# where the host has no setsid (macOS ships none) the installer says so instead.
#
# A second run asks nothing and changes nothing that exists; it only starts what
# is stopped.
#
# Non-interactive: INNERSCAPE_DATABASE_URL="postgresql://..." answers the one
# question ahead of time; without it and without a terminal the default is taken.
set -euo pipefail

REPO_URL="${INNERSCAPE_REPO:-https://github.com/KyaniteLabs/Innerscape.git}"
DEFAULT_HOME="$HOME/innerscape"
DB_CONTAINER=innerscape-db
DB_VOLUME=innerscape-pgdata
DB_IMAGE=postgres:17-alpine
DB_USER=innerscape
DB_NAME=innerscape
API_PORT=3001

say()  { printf '\n==> %s\n' "$*"; }
note() { printf '    %s\n' "$*"; }
die()  { printf '\nError: %s\n' "$*" >&2; exit 1; }
have() { command -v "$1" >/dev/null 2>&1; }

REF=""
while [ $# -gt 0 ]; do
  case "$1" in
    --ref) REF="${2:-}"; [ -n "$REF" ] || die "--ref needs a branch, tag or commit"; shift 2 ;;
    --ref=*) REF="${1#--ref=}"; shift ;;
    *) die "unknown argument: $1 (usage: install.sh [--ref <branch|tag|commit>])" ;;
  esac
done

random_hex()   { node -e 'process.stdout.write(require("crypto").randomBytes(24).toString("hex"))'; }
random_token() { node -e 'process.stdout.write(require("crypto").randomBytes(32).toString("base64"))'; }

# First port from $1 upward on which nothing listens on 127.0.0.1.
free_port() {
  node -e '
    const net = require("net");
    const free = (p) => new Promise((ok) => {
      const s = net.createServer();
      s.once("error", () => ok(false));
      s.listen(p, "127.0.0.1", () => s.close(() => ok(true)));
    });
    (async () => {
      for (let p = Number(process.argv[1]); ; p += 1) if (await free(p)) { console.log(p); return; }
    })();
  ' "$1"
}

api_up() {
  node -e "fetch('http://127.0.0.1:${API_PORT}/health').then((r) => process.exit(r.ok ? 0 : 1), () => process.exit(1))"
}

# Prints a database URL with its password replaced, so it can go on screen.
# The span is greedy up to the LAST @: a password may itself hold a raw @ (N1).
mask_url() { printf '%s' "$1" | sed -E 's#(://[^:/@]+):.*@#\1:<hidden>@#'; }

# --- 1. Find the checkout ------------------------------------------------------
# Under `curl | bash` there is no script directory: use the current directory when
# it is a checkout, otherwise clone to INNERSCAPE_HOME (default ~/innerscape).
if [ -f package.json ] && grep -q '"name": "innerscape"' package.json; then
  ROOT="$PWD"
else
  ROOT="${INNERSCAPE_HOME:-$DEFAULT_HOME}"
  have git || die "git is needed to fetch Innerscape (or run this from a checkout)"
  if [ -f "$ROOT/package.json" ]; then
    say "Using the checkout at $ROOT"
  else
    say "Fetching Innerscape into $ROOT"
    mkdir -p "$(dirname "$ROOT")"
    if [ -n "$REF" ]; then
      # One form for a branch, a tag or a commit: GitHub serves a fetch at any sha.
      git init -q "$ROOT"
      git -C "$ROOT" fetch -q --depth 1 "$REPO_URL" "$REF"
      git -C "$ROOT" checkout -q --detach FETCH_HEAD
    else
      git clone --quiet "$REPO_URL" "$ROOT"
    fi
  fi
  cd "$ROOT"
fi

# --- 2. Prerequisites ---------------------------------------------------------
have node || die "Node.js 22 or later is needed (https://nodejs.org)"
have npm  || die "npm is needed (it ships with Node.js)"
NODE_MAJOR="$(node -p 'process.versions.node.split(".")[0]')"
[ "$NODE_MAJOR" -ge 22 ] || die "Node.js 22 or later is needed; this is $(node -v)"

ENV_FILE="$ROOT/apps/backend/.env"
STATE_DIR="$ROOT/.innerscape"
API_PID_FILE="$STATE_DIR/api.pid"
mkdir -p "$STATE_DIR"

# --- 3. The one question (skipped once apps/backend/.env exists) ---------------
if [ -f "$ENV_FILE" ]; then
  say "apps/backend/.env exists: keeping the database and secret it holds"
  ANSWER=""
else
  ANSWER="${INNERSCAPE_DATABASE_URL:-}"
  if [ -z "$ANSWER" ]; then
    printf '\nWhere is the database? [default: the Postgres this installer starts] '
    if { : </dev/tty; } 2>/dev/null; then
      # The answer usually carries a password: do not echo it. The masked line
      # printed after the file is written confirms what was taken.
      IFS= read -r -s ANSWER </dev/tty || ANSWER=""
      printf '\n'
    else
      printf '(no terminal to answer on, taking the default)\n'
    fi
  fi
  ANSWER="$(printf '%s' "$ANSWER" | tr -d '[:space:]')"
  case "$ANSWER" in
    ""|postgres://*|postgresql://*) ;;
    *) die "answer with a postgresql:// URL, or press Enter for the default" ;;
  esac
fi

# --- 4. The Postgres the installer owns ---------------------------------------
MANAGED_DB=0
if have docker && docker container inspect "$DB_CONTAINER" >/dev/null 2>&1; then
  MANAGED_DB=1
  if [ "$(docker container inspect -f '{{.State.Running}}' "$DB_CONTAINER")" != "true" ]; then
    say "Starting the Postgres container"
    docker start "$DB_CONTAINER" >/dev/null
  fi
fi

# --- 5. First run: the database and the configuration file ---------------------
if [ ! -f "$ENV_FILE" ]; then
  if [ -n "$ANSWER" ]; then
    DATABASE_URL="$ANSWER"
    MANAGED_DB=0
  elif have docker && docker container inspect "$DB_CONTAINER" >/dev/null 2>&1; then
    # The container exists but the file is gone: read back what it was started with.
    DB_PASS="$(docker container inspect -f '{{range .Config.Env}}{{println .}}{{end}}' "$DB_CONTAINER" \
      | sed -n 's/^POSTGRES_PASSWORD=//p')"
    DB_PORT="$(docker container inspect -f '{{(index (index .NetworkSettings.Ports "5432/tcp") 0).HostPort}}' "$DB_CONTAINER")"
    [ -n "$DB_PASS" ] && [ -n "$DB_PORT" ] \
      || die "cannot read the Postgres container $DB_CONTAINER; remove it (docker rm -v $DB_VOLUME $DB_CONTAINER) and run again"
    say "Rewriting apps/backend/.env from the existing Postgres container"
    DATABASE_URL="postgresql://${DB_USER}:${DB_PASS}@127.0.0.1:${DB_PORT}/${DB_NAME}?schema=public"
    MANAGED_DB=1
  elif [ -z "$ANSWER" ]; then
    have docker || die "Docker is needed to start Postgres; install it, or answer the question with your own postgresql:// URL"
    docker info >/dev/null 2>&1 || die "Docker is not running; start it, or answer the question with your own postgresql:// URL"
    DB_PASS="$(random_hex)"
    DB_PORT="$(free_port 5432)"
    say "Creating the database (Postgres container $DB_CONTAINER, 127.0.0.1:$DB_PORT)"
    docker run -d --name "$DB_CONTAINER" --restart unless-stopped \
      -e "POSTGRES_USER=$DB_USER" -e "POSTGRES_PASSWORD=$DB_PASS" -e "POSTGRES_DB=$DB_NAME" \
      -p "127.0.0.1:${DB_PORT}:5432" -v "$DB_VOLUME:/var/lib/postgresql/data" "$DB_IMAGE" >/dev/null
    DATABASE_URL="postgresql://${DB_USER}:${DB_PASS}@127.0.0.1:${DB_PORT}/${DB_NAME}?schema=public"
    MANAGED_DB=1
  fi
  JWT_SECRET="$(random_token)"
  ( umask 077; cat > "$ENV_FILE" <<EOF
# Written by install.sh on $(date -u +%Y-%m-%dT%H:%M:%SZ). Keep this file private.
DATABASE_URL="$DATABASE_URL"
JWT_SECRET="$JWT_SECRET"
PORT="$API_PORT"
NODE_ENV="development"
EOF
  )
  chmod 600 "$ENV_FILE"
  say "Wrote apps/backend/.env (mode 0600)"
  note "DATABASE_URL=$(mask_url "$DATABASE_URL")"
  note "JWT_SECRET=<hidden, ${#JWT_SECRET} characters>"
fi

# --- 6. Install ----------------------------------------------------------------
say "Installing dependencies (npm ci)"
LOCK_HASH="$(sha256sum package-lock.json 2>/dev/null | cut -d' ' -f1 || shasum -a 256 package-lock.json | cut -d' ' -f1)"
if [ -f node_modules/.innerscape-lock.sha256 ] && [ "$(cat node_modules/.innerscape-lock.sha256)" = "$LOCK_HASH" ]; then
  note "already installed for this package-lock.json; skipped"
else
  npm ci
  printf '%s\n' "$LOCK_HASH" > node_modules/.innerscape-lock.sha256
fi
say "Building @innerscape/shared"
npm run build --workspace=packages/shared
say "Generating the database client (prisma generate)"
(cd apps/backend && npx prisma generate)

# --- 7. The schema -------------------------------------------------------------
if [ "$MANAGED_DB" = 1 ]; then
  say "Waiting for Postgres"
  for _ in $(seq 1 30); do
    docker exec "$DB_CONTAINER" pg_isready -h 127.0.0.1 -U "$DB_USER" -d "$DB_NAME" >/dev/null 2>&1 && break
    sleep 1
  done
fi
say "Creating the database schema (prisma migrate deploy)"
(cd apps/backend && npx prisma migrate deploy)

# --- 8. Start -------------------------------------------------------------------
# 1 when this run started the server on a host that has no setsid.
STARTED_WITHOUT_SETSID=0
if api_up; then
  say "The server is already running"
else
  say "Building and starting the server"
  npm run build --workspace=apps/backend
  have setsid || STARTED_WITHOUT_SETSID=1
  (
    cd apps/backend
    # The server must outlive the terminal that ran this line. nohup alone does
    # not make that: Node resets SIGHUP to its default at startup, and the kernel
    # sends SIGHUP to the terminal's foreground process group when the session
    # ends. setsid puts the server in a session of its own, with no controlling
    # terminal to hang up, and execs in place (a background child of a script is
    # no process-group leader), so $! is still the server's pid. Without setsid
    # (macOS ships none) the server keeps the plain line and the note below.
    if [ "$STARTED_WITHOUT_SETSID" = 0 ]; then
      setsid nohup node --env-file=.env dist/server.js </dev/null >"$STATE_DIR/api.log" 2>&1 &
    else
      nohup node --env-file=.env dist/server.js </dev/null >"$STATE_DIR/api.log" 2>&1 &
    fi
    echo $! > "$API_PID_FILE"
  )
  for _ in $(seq 1 30); do
    api_up && break
    sleep 1
  done
  api_up || { tail -n 20 "$STATE_DIR/api.log" >&2 || true; die "the server did not answer on port $API_PORT (log: $STATE_DIR/api.log)"; }
fi

# --- 9. Done --------------------------------------------------------------------
say "Innerscape is running"
note "API      http://localhost:$API_PORT/api/v1"
note "health   http://localhost:$API_PORT/health"
note "logs     tail -f .innerscape/api.log"
if [ "$MANAGED_DB" = 1 ]; then
  note "stop     kill \$(cat .innerscape/api.pid); docker stop $DB_CONTAINER"
else
  note "stop     kill \$(cat .innerscape/api.pid)"
fi
note "again    re-run this installer: it asks nothing and starts only what is stopped"
if [ "$STARTED_WITHOUT_SETSID" = 1 ]; then
  note "note     this host has no setsid: the server stops when the terminal that started it closes; run this line again to start it"
fi
note "plugin   hermes plugins install innerscape"
