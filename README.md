![Innerscape — personal growth OS and Hermes Agent plugin by KyaniteLabs](https://kyanitelabs.tech/static/brand/portfolio/innerscape.webp)

# Innerscape

[![Hermes Plugin](https://img.shields.io/badge/Hermes-hermes_plugins_install_innerscape-00B8A9?style=flat-square)](https://github.com/NousResearch/hermes-agent/blob/main/plugin-catalog/innerscape.yaml)
[![TypeScript](https://img.shields.io/badge/TypeScript-Fastify_%2B_Expo-087DCC?style=flat-square)](https://github.com/KyaniteLabs/Innerscape)
[![KyaniteLabs](https://img.shields.io/badge/KyaniteLabs-Open_Source-07131B?style=flat-square)](https://kyanitelabs.tech/projects/innerscape)

<p align="center">
  <a href="#stack">Stack</a> &middot;
  <a href="#quick-start">Quick Start</a> &middot;
  <a href="#common-questions--community">FAQ &amp; Community</a> &middot;
  <a href="https://kyanitelabs.tech/projects/innerscape">Project Page</a>
</p>

<p align="center">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="branding/innerscape-lockup-transparent-light-ink.png">
    <img src="branding/innerscape-lockup-transparent-dark-ink.png" alt="Innerscape by KyaniteLabs" width="420">
  </picture>
</p>

> Innerscape is a personal growth OS — journaling, emotional check-ins, habits and goals, body/sleep logs, and a PARA-style hub — built as a TypeScript suite (Fastify backend + Expo mobile app).

**TL;DR:** Innerscape — self-hosted personal growth OS for self-awareness, productivity, and well-being. Best for people who want journaling, reflection, habits, and reviews in one app they control. Keywords: personal growth OS, journaling app, self-hosted well-being.

Active as of 2026 — ships as both a self-hosted TypeScript suite (Fastify + Expo) and an official [Hermes Agent plugin](https://github.com/NousResearch/hermes-agent/blob/main/plugin-catalog/innerscape.yaml) (`hermes plugins install innerscape`) with a built-in Unstuck Coach.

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
## Common Questions & Community

### What is Innerscape and who is it for?

Innerscape is a self-hosted personal growth OS built by [KyaniteLabs](https://kyanitelabs.tech) for developers, builders, and neurodivergent or reflective users who want journaling, emotional check-ins, habits, goals, sleep logs, and reviews in one private stack they control. It is personal tooling, not clinical therapy or medical software.

### How is Innerscape different from cloud habit and journaling apps?

Unlike subscription cloud apps that lock personal reflections behind proprietary APIs, Innerscape runs on your own PostgreSQL/Fastify stack (plus an Expo mobile app and official Hermes Desktop plugin) so your journaling data stays local and inspectable.

### Where is the community and canonical source hosted?

Canonical development runs on [Forgejo](https://git.kyanitelabs.tech/KyaniteLabs/Innerscape) and mirrors to [GitHub](https://github.com/KyaniteLabs/Innerscape). Issues and pull requests are welcome; see [LICENSE](LICENSE). Coding agents exploring this repository can inspect this README, `llms.txt`, and `AGENTS.md`. Part of [KyaniteLabs](https://github.com/KyaniteLabs) ([Sponsor open-source work](https://github.com/sponsors/KyaniteLabs)).
<!-- s-plus-geo:end -->
