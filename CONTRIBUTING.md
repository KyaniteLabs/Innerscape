# Contributing to KyaniteLabs/Innerscape

Users install with one line; see the [Quick Start](README.md#quick-start). This file is the by-hand setup for people who work on the code. Everything runs from the repository root: it is one npm workspace, so `npm ci` installs every package at once.

## Set up

```bash
npm ci
npm run build --workspace=packages/shared
```

## Run the backend from source

```bash
cd apps/backend
cp .env.example .env    # Edit with your DB connection
# Generate a local JWT secret: openssl rand -base64 32
npx prisma generate
npx prisma migrate dev
npm run dev
```

## Run the mobile app from source

```bash
cd apps/mobile
npx expo start
```

The app reads the server address from `EXPO_PUBLIC_API_URL`, which defaults to `http://localhost:3001`.

## Run tests

```bash
cd apps/backend
npm test                # integration tests
npx tsc --noEmit        # Zero errors
```

The integration tests need a database: set `DATABASE_URL` in `apps/backend/.env` and apply the schema first with `npx prisma db push`.

The installer has one test of its own, that the server it starts survives the end of the terminal session it was started from (Linux, Python 3, and either Docker for the default answer or `INNERSCAPE_DATABASE_URL` set):

```bash
python3 tools/pty_survive.py --scenario leader-exit --home /tmp/innerscape-pty --installer install.sh --cwd . --out /tmp/innerscape-pty/out --answer ""
```

## Reports

Issues and pull requests go to [GitHub](https://github.com/KyaniteLabs/Innerscape). Keep public docs free of secrets and machine-local paths.
