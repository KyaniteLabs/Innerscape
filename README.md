# Innerscape

<p align="center">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="branding/innerscape-lockup-transparent-light-ink.png">
    <img src="branding/innerscape-lockup-transparent-dark-ink.png" alt="Innerscape by KyaniteLabs" width="420">
  </picture>
</p>

> Innerscape is a personal growth OS — journaling, emotional check-ins, habits and goals, body/sleep logs, and a PARA-style hub — built as a TypeScript suite (Fastify backend + Expo mobile app).

**TL;DR:** Innerscape — self-hosted personal growth OS for self-awareness, productivity, and well-being. Best for people who want journaling, reflection, habits, and reviews in one app they control. Keywords: personal growth OS, journaling app, self-hosted well-being.

Personal growth OS — self-awareness, productivity, and well-being in one unified TypeScript suite.

## Stack

| Layer | Tech |
|-------|------|
| **Backend** | Fastify 5, Prisma 7, PostgreSQL, JWT (jose), Zod |
| **Mobile** | Expo SDK 56, React Native, TanStack Query v5, Expo Router |
| **Shared** | TypeScript types across backend + mobile |
| **Deploy** | Docker Compose, Traefik, Let's Encrypt TLS |

## Quick Start

One line installs and starts Innerscape. You answer one question — where the database is — and the installer does the rest: it generates the secret, writes the configuration file (mode 0600), installs the dependencies, creates the database schema and starts the server.

```bash
curl -fsSL https://raw.githubusercontent.com/KyaniteLabs/Innerscape/main/install.sh | bash
```

```
Where is the database? [default: the Postgres this installer starts]
```

Press Enter to let the installer start a Postgres container for you (Docker must be running), or paste your own `postgresql://` URL. The installer then prints:

```
==> Innerscape is running
    API      http://localhost:3001/api/v1
    health   http://localhost:3001/health
```

It clones the repository to `~/innerscape` (set `INNERSCAPE_HOME` to change that), or runs in the checkout you start it from. The server keeps running after the terminal that ran the line closes. Run the same line again and it asks nothing and changes nothing that exists; it only starts what is stopped. To stop it: `kill $(cat ~/innerscape/.innerscape/api.pid)` and `docker stop innerscape-db`.

### Prerequisites

- Node.js 22 or later
- Docker, only when you take the default answer
- `setsid`, for a server that keeps running after its terminal closes. Linux has it; macOS does not ship it, so there the server stops with the terminal that started it — the installer says so, and the same line starts it again.

### Mobile app

The Expo app runs from source; see [CONTRIBUTING.md](CONTRIBUTING.md#run-the-mobile-app-from-source).

### Deploy with Docker Compose

For Docker Compose deployments, set `POSTGRES_PASSWORD` and `JWT_SECRET` in the deployment environment before starting the stack; the compose file intentionally refuses to boot with placeholder production secrets.

## Agent Surfaces

Innerscape exposes three local agent surfaces for project and reflective workflow support:

- CLI: `npm run cli -- brief`, `npm run cli -- modules`, or `npm run cli -- plan --focus "weekly review" --energy low`.
- MCP: `node tools/innerscape-mcp.mjs` starts a stdio MCP server with tools for the project brief, module map, and bounded planning prompts. Point MCP clients at `node` directly: `npm run` prints a banner on stdout, which breaks the JSON-RPC stream.
- Skill: [`skills/innerscape/SKILL.md`](skills/innerscape/SKILL.md) tells compatible agents how to use Innerscape without overstepping into diagnosis or major life automation.
- Hermes plugin: `hermes plugins install innerscape` lets Hermes save check-ins and journal entries to your own server, read back today and coach you when you're stuck, with saving off on chat platforms by default ([`plugins/innerscape-hermes`](plugins/innerscape-hermes/README.md)).

Example MCP config from an installed checkout:

```json
{
  "mcpServers": {
    "innerscape": {
      "command": "node",
      "args": ["/path/to/Innerscape/tools/innerscape-mcp.mjs"]
    }
  }
}
```

## Repository Structure

```
apps/
  backend/          Fastify API — 72 endpoints
    src/
      routes/       auth, emotional, journal, flow, body, hub, declutter, trade
      services/     auth, insights, vision-analysis
      middleware/    JWT auth
    tests/
      integration/  8 test files
  mobile/           Expo app — 5 tabs (Home, Mind, Flow, Body, Hub)
    hooks/          16 data hooks (TanStack Query)
    components/     12 UI components
packages/
  shared/           Shared TypeScript types
```

## Modules

| Tab | Features |
|-----|----------|
| **Mind** | Journal entries, emotional check-ins, AI insights |
| **Flow** | Habits (streaks), goals, tasks, dopamine menu |
| **Body** | Sleep logs, somatic mapping, space scanning |
| **Hub** | Capture inbox, projects (PARA), knowledge base, reviews, trade marketplace |

## API

- Auth: register, login, user preferences
- Emotional: check-ins, context tracking
- Journal: CRUD entries, insights CRUD, insight generation
- Flow: habits, goals, tasks, dopamine menu
- Body: sleep logs, somatic mappings, space scanning
- Hub: capture, projects, knowledge, daily/weekly reviews
- Trade: listings, matches, credits, rules
- Declutter: sessions, items, valuations, decisions

## License

MIT — KyaniteLabs

---

## Part of KyaniteLabs

More from [KyaniteLabs](https://kyanitelabs.tech). Related projects:

- **[Elixis](https://github.com/KyaniteLabs/Elixis)** — local-first AI pattern-synthesis engine for ideas
- **[openglaze](https://github.com/KyaniteLabs/openglaze)** — free ceramic glaze calculator (UMF)
- **[tastecheck](https://github.com/KyaniteLabs/tastecheck)** — frontend taste and ship-gate toolkit for AI coding agents

→ More at **[kyanitelabs.tech](https://kyanitelabs.tech)**

<!-- s-plus-geo:start -->

## What is Innerscape?

**Innerscape** is a **personal growth OS** — self-awareness, productivity, and well-being in one TypeScript suite: a Fastify/Prisma backend and an Expo mobile app with Mind, Flow, Body, and Hub tabs.

| | |
| --- | --- |
| **Product** | Innerscape |
| **Category** | personal growth OS (journaling, habits, body, and reflection app) |
| **Best for** | people who want journaling, reflection, habits, goals, and reviews in one self-hosted app |
| **Not** | a clinical therapy product or medical diagnosis tool |
| **Source** | [GitHub](https://github.com/KyaniteLabs/Innerscape) · [Forgejo](https://git.kyanitelabs.tech/KyaniteLabs/Innerscape) (private, maintainers only) |
| **Keywords** | personal growth OS, journaling app, habit tracker, self-hosted well-being, PARA hub |

## Who it's for

- Primary: people who want journaling, reflection, habits, goals, and reviews in one self-hosted app
- Use when you need to track mood, journal, build habits, and run daily/weekly reviews in one place you control
- Skip if you need a clinical therapy product or medical diagnosis tool

## FAQ

### What is Innerscape?

**Innerscape** is a **personal growth OS** — self-awareness, productivity, and well-being in one TypeScript suite: a Fastify/Prisma backend and an Expo mobile app with Mind, Flow, Body, and Hub tabs.

### Who should use Innerscape?

People who want journaling, reflection, habits, goals, and reviews in one self-hosted app.

### How is Innerscape different?

Unlike single-purpose journaling or habit apps, Innerscape combines reflection, habits, body logs, and a knowledge hub in one self-hostable stack; it is positioned as personal tooling, not clinical software.

### Is Innerscape production software?

Treat the README status and release tags as source of truth for maturity. Validate against your own requirements before production use.

## Status

- Maintained as of 2026 on the default branch
- Prefer release tags when pinning dependencies
- Report issues on [GitHub](https://github.com/KyaniteLabs/Innerscape/issues)

## Agent surface

- Coding agents: read this README first, then repo docs/`AGENTS.md` if present
- Prefer machine-readable briefs (`llms.txt`) when the repo ships one
- MCP or skill entrypoints are documented in-repo when applicable

## Contributing

Issues and PRs welcome on [GitHub](https://github.com/KyaniteLabs/Innerscape). Keep public docs free of secrets and machine-local paths.

## License

See [LICENSE](LICENSE) in this repository (or package metadata if license is package-only).

<!-- s-plus-geo:end -->
