<div align="center">

# FusionClaw

### All hustle. No luck. One database.

**The business-data layer for an agent runtime.** Your agent already runs your machine; this is how it reads and writes your business — customers, jobs, invoices, expenses and notes — over MCP, on one Postgres you own. Per-agent scoped keys, a confirmation gate on anything destructive, rate limits, and an audit log of every call it made.


[![Next.js](https://img.shields.io/badge/Next.js-16-black?logo=next.js)](https://nextjs.org)
[![TypeScript](https://img.shields.io/badge/TypeScript-strict-3178C6?logo=typescript)](https://typescriptlang.org)
[![Tailwind](https://img.shields.io/badge/Tailwind-v4-06B6D4?logo=tailwindcss)](https://tailwindcss.com)
[![Drizzle](https://img.shields.io/badge/Drizzle-ORM-C5F74F?logo=drizzle)](https://orm.drizzle.team)
[![License: MIT](https://img.shields.io/badge/License-MIT-yellow.svg)](LICENSE)
[![CI](https://github.com/Fusion-Data-Company/FusionClaw/actions/workflows/ci.yml/badge.svg)](https://github.com/Fusion-Data-Company/FusionClaw/actions/workflows/ci.yml)
[![GitHub stars](https://img.shields.io/github/stars/Fusion-Data-Company/FusionClaw?style=social)](https://github.com/Fusion-Data-Company/FusionClaw)

[fusionclaw.app](https://fusionclaw.app) · [Live demo, no login](https://fusionclaw-demo.vercel.app/dashboard) · [Hosted tier — $99/mo, 14-day trial](https://buy.stripe.com/bJe00j7Hdcy87wb8h8aAw0c) · [Docs](docs/index.md) · [Discussions](https://github.com/Fusion-Data-Company/FusionClaw/discussions) · [Vision](VISION.md) · [Contributing](CONTRIBUTING.md)

</div>

---

## What is FusionClaw?

FusionClaw is a unified business platform built for small business owners and agencies who want one tool instead of ten. It merges CRM, employee ops, content creation, marketing, and bookkeeping into a single Next.js application — and exposes everything through MCP so AI agents like Claude Code can run your business alongside you.

### What sets it apart — agent-native from the metal up

Most CRMs added a chat sidebar. FusionClaw is built around a self-improving agent fleet:

- **🪄 Skill Forge** — Type a one-line goal, get a working skill (prompt + eval criteria + seed test cases) in 5 seconds
- **🧠 Karpathy reflection loop** — Every Monday at 6am the worst-performing skill gets analyzed and 3 prompt edits proposed
- **⚡ Reasoning trace streaming** — Watch agents think live; tool calls render as expandable nodes, final output as interactive UI
- **🎨 Generative UI** — Skills return scorecards, email previews, intel cards — not walls of text
- **🧪 Eval Studio** — Per-skill test cases with pass/fail matrix; 80% rate gates promotion to production
- **👥 Council mode** — 3 agents (Sales, Researcher, Closer) debate every deal, then synthesize a verdict
- **🎙️ Voice agent** — Full-duplex via OpenAI Realtime; talk to your CRM, run skills, create tasks
- **🌐 Browser-using skills** — Hand a URL, get back structured intel; ready to swap to Stagehand for full automation
- **💰 Cost-optimized routing** — Thompson sampling bandit picks the cheapest model that hits your eval bar
- **📚 Wiki memory** — The agent's memory layer is a transparent wiki you can read, edit, and curate (no opaque vector DB)
- **🛒 Skill Marketplace** — One-click install of curated templates with seed evals included

### Standard business capabilities

- **CRM & Pipeline** — virtualised lead table that stays responsive on large imports, full inline editing, drag-and-drop kanban, complete lead lifecycle
- **Employee Ops** — Shift tracking, daily checklists, task management, accountability reports
- **Content Studio** — OpenRouter streaming chat, fal.ai image generation, WordPress publishing
- **Marketing** — Email campaigns, AI content queue with approval workflow, content calendar
- **Finance** — Invoices with line items, expense tracking (10 categories), P&L dashboard with tax estimates
- **MCP Server** — 100+ tools exposing the entire platform to MCP-compatible agents with a single API key
- **Webhooks · Workflows · Activity Stream** — Inbound webhooks fire skills; outbound webhooks fire on lead/task/skill events; live activity stream shows every run + cost + latency

## One-line install (for you or your agent)

```bash
curl -fsSL https://fusionclaw.app/install.sh | bash
```

Or paste this to Claude Code, Codex or Cursor: *Read https://fusionclaw.app/agent.md and set up FusionClaw on this machine by following it exactly.*

It builds out your agent's dots under your HOME, no sudo: a business brain in `~/.fusionclaw/brain`, five `fusionclaw-*` skills in `~/.claude/skills` and `~/.agents/skills`, a marked block in `CLAUDE.md` / `AGENTS.md`, the MCP server built and registered in Claude Code, Cursor and Codex, a scoped agent key in `~/.fusionclaw/env` (chmod 600) and a `fusionclaw` command. Idempotent, backs up anything it changes to `~/.fusionclaw/backups/`. Undo: `~/.fusionclaw/bin/fusionclaw uninstall`. Source: [`installer/install.sh`](installer/install.sh).

## Quick Start (run the full app from source)

```bash
git clone https://github.com/Fusion-Data-Company/FusionClaw.git
cd FusionClaw
npm install
npm run onboard    # interactive: DB URL, optional API keys, MCP key, optional OWNER_PASSWORD
npm run dev        # http://localhost:3000 — no login required on localhost
```

**What you should see:** the landing page at `localhost:3000`. Click **Live Demo** → you're routed straight into the app at `/dashboard`. **No signup, no Clerk, no third-party auth.** On localhost you're trusted automatically. When you deploy to Vercel or your own server, you set a single `OWNER_PASSWORD` env var to gate the UI. Agents authenticate with the MCP API key.

> The `onboard` command creates your `.env.local`, pushes the database schema, generates a secure MCP API key, and optionally generates an `OWNER_PASSWORD` for deployed instances. Full docs at **[docs/](docs/index.md)** — setup, install paths, concepts, MCP reference, modules, security, troubleshooting.

## Modules

| Module        | Pages                                                       | Description                                                 |
| ------------- | ----------------------------------------------------------- | ----------------------------------------------------------- |
| **Command**   | Dashboard, Today, Tasks, Employees, Reports                 | Daily operations hub with shift tracking and accountability |
| **Finance**   | Invoices, Expenses, Financials                              | Bookkeeping with P&L charts, tax estimates, overdue alerts  |
| **Contacts**  | Leads Database, Pipeline                                    | CRM with a virtualised lead table and a kanban pipeline     |
| **Marketing** | Campaigns, AI Queue, Studio, Gallery, Publishing            | Content creation and distribution pipeline                  |
| **System**    | Knowledge Base, Chat, Agents, Cron Jobs, Branding, Settings | AI assistant, automation, and platform configuration        |

## MCP server — `fusionclaw-mcp`

276 tools over 31 tables, published to npm. Install is one line and the config
is whatever your runtime already uses. Full documentation, scope grammar and
the Hermes / OpenClaw / Claude Code configs are in
[`mcp-server/README.md`](mcp-server/README.md).

```bash
npm install && npm run mcp:build          # until the package is on npm
node mcp-server/dist/index.js keygen --name my-agent --scopes "read:*"
node mcp-server/dist/index.js doctor
```

The package is publish-ready (`bin`, `files`, `engines`, `prepublishOnly`) but
**not published yet**, so `npx -y fusionclaw-mcp` does not resolve today. Every
config snippet shows both spellings.

```json
{
  "mcpServers": {
    "fusionclaw": {
      "command": "node",
      "args": ["/path/to/FusionClaw/mcp-server/dist/index.js"],
      "env": {
        "DATABASE_URL": "postgres://…",
        "FUSIONCLAW_MCP_KEY": "fcw_sk_…"
      }
    }
  }
}
```

Every call passes the same gate: authenticate, scope, rate limit, confirm, run,
audit. A key only sees the tools it may run — a read-only agent is handed 77
tools, not 276.

| Category    | Tools | Real names |
| ----------- | ----- | ---------- |
| CRUD        | 248   | `db_leads_list`, `db_invoices_create`, `db_expenses_bulk_create`, `db_wikiPages_update` |
| Query       | 4     | `query_raw_sql` (SELECT only), `query_aggregate` |
| Analytics   | 7     | `analytics_dashboard`, `analytics_leads_pipeline`, `analytics_leads_forecast` |
| AI          | 5     | `ai_chat`, `ai_analyze_data`, `ai_humanize` |
| System      | 10    | `system_schema_info`, `system_db_health`, `system_cron_list` |
| Meta        | 2     | `fusionclaw_whoami`, `fusionclaw_audit_tail` |

Earlier versions of this table listed `leads_list`, `invoices_create` and
`expenses_delete`. Two of those names never existed and the other was wrong;
invoices and expenses were not exposed over MCP at all until v2.

## Tech Stack

| Layer          | Technology                            |
| -------------- | ------------------------------------- |
| Framework      | Next.js 16 (App Router, Turbopack)    |
| Database       | Neon PostgreSQL + Drizzle ORM         |
| Styling        | Tailwind CSS v4 (dark mode only)      |
| Components     | Radix UI, Framer Motion               |
| Tables         | TanStack Table v8 + TanStack Virtual  |
| Drag & Drop    | @hello-pangea/dnd                     |
| Charts         | Recharts                              |
| AI Text        | OpenRouter API (streaming SSE)        |
| AI Images      | fal.ai (Flux, Nano Banana)            |
| Storage        | Vercel Blob                           |
| Agent Protocol | Model Context Protocol SDK            |
| Testing        | Playwright (47+ E2E and API tests)    |
| Deployment     | Vercel                                |

## Project Structure

```
app/
  (app)/             23 authenticated pages
  api/               35+ REST API endpoints
components/
  primitives/        GlassCard, base components
  effects/           SpotlightCard, animations
  leads/             TanStack table, pipeline, editable cells
lib/
  actions/           13 server action modules
  db/                Drizzle schema (33 tables)
  validations/       Zod schemas for all mutations
  images/            fal.ai client
  openrouter/        AI prompt templates
mcp-server/          fusionclaw-mcp — 276-tool MCP server (separate build, published to npm)
tests/               Playwright E2E and API tests
docs/                Setup guide, architecture, MCP reference
```

## Scripts

| Command | Description |
|---------|-------------|
| `npm run dev` | Start dev server (Turbopack) |
| `npm run build` | Production build |
| `npm run deploy:preview` | Upload a local preview to the linked Vercel project. Build the branch first with `vercel build --target=preview`. |
| `npm run onboard` | Interactive setup wizard |
| `npm run mcp` | Start MCP server |
| `npm run mcp:build` | Build MCP server |
| `npm run db:push` | Push schema to database |
| `npm run db:seed` | Seed demo data |
| `npm run key:rotate` | Rotate MCP API key |

## Documentation

| Document | Description |
|----------|-------------|
| [Vision](VISION.md) | Why FusionClaw exists and where it's going |
| [Roadmap](ROADMAP.md) | What's coming in v1.1 and v1.2 |
| [Setup Guide](docs/setup-guide.md) | Installation, configuration, deployment |
| [Architecture](docs/architecture.md) | System design, data flow, schema overview |
| [MCP server README](mcp-server/README.md) | Scopes, confirmation gate, audit log, and the Hermes / OpenClaw / Claude Code configs |
| [Contributing](CONTRIBUTING.md) | How to contribute, code style, PR process |
| [Changelog](CHANGELOG.md) | Version history and release notes |
| [Security](SECURITY.md) | Vulnerability reporting policy |

## Self-Hosting

```bash
# Clone and configure
git clone https://github.com/Fusion-Data-Company/FusionClaw.git
cd FusionClaw
cp .env.example .env.local    # edit with your keys
npm install
npx drizzle-kit push           # create database tables
npm run dev                    # http://localhost:3000
```

See [.env.example](.env.example) for all required environment variables.

## Star History

<a href="https://star-history.com/#Fusion-Data-Company/FusionClaw&Date">
 <picture>
   <source media="(prefers-color-scheme: dark)" srcset="https://api.star-history.com/svg?repos=Fusion-Data-Company/FusionClaw&type=Date&theme=dark" />
   <source media="(prefers-color-scheme: light)" srcset="https://api.star-history.com/svg?repos=Fusion-Data-Company/FusionClaw&type=Date" />
   <img alt="Star History Chart" src="https://api.star-history.com/svg?repos=Fusion-Data-Company/FusionClaw&type=Date" />
 </picture>
</a>

## Contributing

We welcome contributions. Please read our [Contributing Guide](CONTRIBUTING.md) and [Code of Conduct](CODE_OF_CONDUCT.md) before submitting a PR.

Looking for a place to start? Check out issues labeled [`good first issue`](https://github.com/Fusion-Data-Company/FusionClaw/labels/good%20first%20issue).

## Contributors

<a href="https://github.com/Fusion-Data-Company/FusionClaw/graphs/contributors">
  <img src="https://contrib.rocks/image?repo=Fusion-Data-Company/FusionClaw" />
</a>

## License

[MIT License](LICENSE) — free for any use, including commercial. Fork it, ship it, sell it. Just keep the copyright notice.

---

<div align="center">

Built by [Fusion Data Company](https://fusiondataco.com)

If this is useful, give it a star. It helps more than you think.

</div>
