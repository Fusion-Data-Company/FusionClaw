#!/usr/bin/env bash
# FusionClaw installer: one command that builds out an agent's "dots".
#
#   curl -fsSL https://fusionclaw.app/install.sh | bash
#
# What it does (all of it under your own HOME, no sudo):
#   ~/.fusionclaw/            home base: bin/, brain/, env (chmod 600), keys.json, app/, backups/
#   ~/.fusionclaw/brain/      BUSINESS.md, PLAYBOOK.md, MEMORY.md: the context your agent reads
#   ~/.claude/skills/ and ~/.agents/skills/   five fusionclaw-* skills (Claude Code, Codex, Cursor, others)
#   ~/.claude/CLAUDE.md, ~/.codex/AGENTS.md, ~/.gemini/GEMINI.md   one marked FusionClaw block
#   MCP registration          Claude Code, Cursor (~/.cursor/mcp.json), Codex (~/.codex/config.toml)
#   ~/.zshrc / ~/.bashrc      one marked PATH line for ~/.fusionclaw/bin
#
# Rules it keeps: idempotent (run it again any time), backs up every file before it changes it,
# never deletes your files, never prints a secret, reads keys only from your own environment.
#
# Options (env vars):
#   DATABASE_URL=...              your Postgres (Neon free tier works). Saved to ~/.fusionclaw/env
#   FUSIONCLAW_SCOPES=read:*,write:*   scopes for the agent key it mints (default shown)
#   FUSIONCLAW_SKIP_MCP=1         skip downloading and building the MCP server
#   FUSIONCLAW_NONINTERACTIVE=1   never prompt
#   FUSIONCLAW_HOME=~/.fusionclaw where it lives
#   FUSIONCLAW_REF=main           git ref of github.com/Fusion-Data-Company/FusionClaw to build
# Undo:  ~/.fusionclaw/bin/fusionclaw uninstall
#   (or: curl -fsSL https://fusionclaw.app/install.sh | bash -s -- --uninstall)

set -eu

fc_init() {
  FC_VERSION="2026.12.11"
  FC_URL="${FUSIONCLAW_URL:-https://fusionclaw.app}"
  FC_REPO="https://github.com/Fusion-Data-Company/FusionClaw"
  FC_REF="${FUSIONCLAW_REF:-main}"
  FC_HOME="${FUSIONCLAW_HOME:-$HOME/.fusionclaw}"
  FC_APP="$FC_HOME/app"
  FC_BIN="$FC_HOME/bin"
  FC_BRAIN="$FC_HOME/brain"
  FC_ENV="$FC_HOME/env"
  FC_KEYS="$FC_HOME/keys.json"
  FC_MANIFEST="$FC_HOME/manifest.txt"
  FC_TS="$(date +%Y%m%d-%H%M%S)"
  FC_BACKUP="$FC_HOME/backups/$FC_TS"
  FC_BEGIN="fusionclaw:begin"
  FC_END="fusionclaw:end"
  FC_OS="$(uname -s 2>/dev/null || echo unknown)"
  FC_CHANGED=0
  FC_SKILLS="fusionclaw fusionclaw-onboard fusionclaw-daily-brief fusionclaw-pipeline fusionclaw-cash"
}

fc_say()  { printf '  \033[36m>\033[0m %s\n' "$*"; }
fc_ok()   { printf '  \033[32m+\033[0m %s\n' "$*"; }
fc_same() { printf '  \033[90m=\033[0m %s\n' "$*"; }
fc_warn() { printf '  \033[33m!\033[0m %s\n' "$*"; }
fc_short() { case "$1" in "$HOME"/*) printf '~/%s' "${1#"$HOME"/}" ;; *) printf '%s' "$1" ;; esac; }

fc_manifest_add() {
  mkdir -p "$FC_HOME"
  touch "$FC_MANIFEST"
  grep -qxF "$1" "$FC_MANIFEST" 2>/dev/null || printf '%s\n' "$1" >> "$FC_MANIFEST"
}

# Copy a file into this run's backup folder before anything changes it.
fc_backup() {
  [ -e "$1" ] || return 0
  local rel dest
  case "$1" in "$HOME"/*) rel="${1#"$HOME"/}" ;; *) rel="abs$1" ;; esac
  dest="$FC_BACKUP/$rel"
  mkdir -p "$(dirname "$dest")"
  cp -p "$1" "$dest"
  fc_say "backed up $(fc_short "$1") -> $(fc_short "$dest")"
}

# Install a file from a temp file: create, skip if identical, or back up and replace.
fc_put() {
  local src="$1" dest="$2" mode="${3:-}"
  mkdir -p "$(dirname "$dest")"
  if [ -f "$dest" ] && cmp -s "$src" "$dest"; then
    fc_same "unchanged $(fc_short "$dest")"
    rm -f "$src"
  else
    if [ -f "$dest" ]; then fc_backup "$dest"; fc_ok "updated $(fc_short "$dest")"; else fc_ok "created $(fc_short "$dest")"; fi
    mv "$src" "$dest"
    FC_CHANGED=$((FC_CHANGED + 1))
  fi
  if [ -n "$mode" ]; then chmod "$mode" "$dest"; fi
  fc_manifest_add "file $dest"
}

# Create a file only if it does not exist yet (user-owned files, never overwritten).
fc_seed() {
  local src="$1" dest="$2"
  mkdir -p "$(dirname "$dest")"
  if [ -e "$dest" ]; then fc_same "kept your $(fc_short "$dest")"; rm -f "$src"
  else mv "$src" "$dest"; fc_ok "created $(fc_short "$dest")"; FC_CHANGED=$((FC_CHANGED + 1)); fi
}

# Insert or refresh a marked block inside a text file. style: html or hash.
fc_block() {
  local file="$1" body="$2" style="$3" open close tmp
  if [ "$style" = "html" ]; then open="<!-- $FC_BEGIN -->"; close="<!-- $FC_END -->"; else open="# $FC_BEGIN"; close="# $FC_END"; fi
  tmp="$(mktemp)"
  mkdir -p "$(dirname "$file")"
  if [ -f "$file" ] && grep -qF "$open" "$file"; then
    awk -v o="$open" -v c="$close" -v bf="$body" '
      $0 == o { print o; while ((getline line < bf) > 0) print line; print c; skip = 1; next }
      $0 == c && skip { skip = 0; next }
      !skip { print }' "$file" > "$tmp"
  else
    if [ -f "$file" ]; then cat "$file" > "$tmp"; if [ -s "$file" ]; then printf '\n' >> "$tmp"; fi; fi
    { printf '%s\n' "$open"; cat "$body"; printf '%s\n' "$close"; } >> "$tmp"
  fi
  if [ -f "$file" ] && cmp -s "$tmp" "$file"; then
    fc_same "unchanged block in $(fc_short "$file")"; rm -f "$tmp"
  else
    if [ -f "$file" ]; then fc_backup "$file"; fc_ok "updated block in $(fc_short "$file")"; else fc_ok "created $(fc_short "$file")"; fi
    cat "$tmp" > "$file"; rm -f "$tmp"
    FC_CHANGED=$((FC_CHANGED + 1))
  fi
  fc_manifest_add "block $style $file"
}

fc_unblock() {
  local file="$1" style="$2" open close tmp
  [ -f "$file" ] || return 0
  if [ "$style" = "html" ]; then open="<!-- $FC_BEGIN -->"; close="<!-- $FC_END -->"; else open="# $FC_BEGIN"; close="# $FC_END"; fi
  grep -qF "$open" "$file" || return 0
  tmp="$(mktemp)"
  awk -v o="$open" -v c="$close" '
    pend { pend = 0; if ($0 == o) { skip = 1; next } print "" }
    $0 == o { skip = 1; next }
    $0 == c && skip { skip = 0; next }
    skip { next }
    $0 == "" { pend = 1; next }
    { print }
    END { if (pend) print "" }' "$file" > "$tmp"
  fc_backup "$file"
  cat "$tmp" > "$file"; rm -f "$tmp"
  fc_ok "removed FusionClaw block from $(fc_short "$file")"
}

fc_node_ok() {
  command -v node >/dev/null 2>&1 || return 1
  local major
  major="$(node -p 'process.versions.node.split(".")[0]' 2>/dev/null || echo 0)"
  [ "$major" -ge 20 ] 2>/dev/null
}

fc_env_get() {
  [ -f "$FC_ENV" ] || return 0
  sed -n "s/^export $1='\(.*\)'$/\1/p" "$FC_ENV" | tail -1
}

# Add KEY=value to ~/.fusionclaw/env unless it is already set there. Values are never printed.
fc_env_set() {
  local key="$1" val="$2"
  [ -n "$val" ] || return 0
  touch "$FC_ENV"; chmod 600 "$FC_ENV"
  if grep -q "^export $key=" "$FC_ENV"; then fc_same "$key already saved in $(fc_short "$FC_ENV")"; return 0; fi
  case "$val" in *"'"*) fc_warn "$key contains a single quote; not saved"; return 0 ;; esac
  printf "export %s='%s'\n" "$key" "$val" >> "$FC_ENV"
  fc_ok "saved $key to $(fc_short "$FC_ENV") (value hidden)"
  FC_CHANGED=$((FC_CHANGED + 1))
}

fc_can_prompt() {
  [ -z "${FUSIONCLAW_NONINTERACTIVE:-}" ] || return 1
  [ -z "${CI:-}" ] || return 1
  ( : < /dev/tty ) 2>/dev/null
}

# ---------------------------------------------------------------- the dots

fc_write_brain() {
  local t
  mkdir -p "$FC_BRAIN/briefs"
  t="$(mktemp)"; cat > "$t" <<'FCEOF'
# BUSINESS.md

Your agent reads this before any business task. Fill it in once (or run the
fusionclaw-onboard skill and let your agent interview you). Keep it short.

## The business
- Name:
- What we sell, to whom:
- Service area / market:
- Average job or deal size:
- How leads come in (site form, calls, referrals, ads):

## People
- Owner:
- Team and who does what:

## Money
- Pricing rules and minimums:
- Payment terms (net 15, deposit, etc.):
- Monthly revenue goal:

## Tools
- Email / calendar:
- Website:
- Other systems the agent may read:
FCEOF
  fc_seed "$t" "$FC_BRAIN/BUSINESS.md"
  t="$(mktemp)"; cat > "$t" <<'FCEOF'
# PLAYBOOK.md

House rules for your agent. Edit freely; the agent follows these over its defaults.

- Never send an email, text or invoice to a customer without my OK on the exact text.
- Never delete records. Mark them lost or archived instead.
- Follow up on a new lead within 1 business day; a quote within 3.
- Chase an overdue invoice at 1, 7 and 14 days past due, friendly first.
- Every morning, give me the daily brief: money in, money owed, today's jobs, leads going cold.
FCEOF
  fc_seed "$t" "$FC_BRAIN/PLAYBOOK.md"
  t="$(mktemp)"; cat > "$t" <<'FCEOF'
# MEMORY.md

Durable facts the agent learned, newest first. One line each, dated. The agent
appends here; you can edit or prune anything.

FCEOF
  fc_seed "$t" "$FC_BRAIN/MEMORY.md"
}

fc_skill_body() {
  case "$1" in
  fusionclaw) cat <<'FCEOF'
---
name: fusionclaw
description: Use for any business task on this machine (customers, leads, jobs, tasks, invoices, expenses, notes, reports). Explains the FusionClaw MCP tools, the brain files in ~/.fusionclaw/brain, and the house rules.
---

# FusionClaw

FusionClaw is the owner's business database, exposed to you over MCP as the
`fusionclaw` server, plus a small brain of markdown files.

## Start every business task
1. Read ~/.fusionclaw/brain/BUSINESS.md and ~/.fusionclaw/brain/PLAYBOOK.md.
   PLAYBOOK rules beat your defaults.
2. Call `fusionclaw_whoami` once to see your key's scopes. Do not try tools outside them.
3. Read before you write: list or query first, then change one thing at a time.

## Tools (names are real)
- CRUD per table: db_<table>_list | _get | _create | _update | _delete | _bulk_create
  e.g. db_leads_list, db_invoices_create, db_expenses_bulk_create, db_tasks_update, db_wikiPages_update
- Query: query_raw_sql (SELECT only), query_aggregate
- Analytics: analytics_dashboard, analytics_leads_pipeline, analytics_leads_forecast
- System: system_schema_info (table and column names), system_db_health
- Meta: fusionclaw_whoami, fusionclaw_audit_tail (what you already did)

Destructive calls return CONFIRMATION_REQUIRED with a preview and a single-use
token. Show the owner the preview and only confirm after they say yes.

## Memory
Append durable facts (a customer's preference, a price the owner set, a rule)
to ~/.fusionclaw/brain/MEMORY.md as one dated line, newest first.

## When it breaks
Run `~/.fusionclaw/bin/fusionclaw doctor`. DATABASE_URL missing means the owner has
not connected a database yet: use the fusionclaw-onboard skill.

## Never
Send customer messages, delete records, or change money amounts without the
owner's explicit OK on that exact action.
FCEOF
  ;;
  fusionclaw-onboard) cat <<'FCEOF'
---
name: fusionclaw-onboard
description: First-run setup for FusionClaw. Use when the owner just installed FusionClaw, when ~/.fusionclaw/brain/BUSINESS.md is mostly blank, or when fusionclaw doctor says DATABASE_URL is missing.
---

# FusionClaw onboarding

Goal: in about ten minutes the owner has a filled-in brain, a connected
database and an agent that can read their business.

1. Run `~/.fusionclaw/bin/fusionclaw status` and show the owner the result.
2. Interview the owner, one short question at a time, and fill in
   ~/.fusionclaw/brain/BUSINESS.md. Show the final file before saving.
3. Ask which PLAYBOOK.md rules they want changed. Edit only what they say.
4. Database. If DATABASE_URL is missing:
   - Suggest a free Neon Postgres (https://neon.tech, free tier).
   - Ask the owner to run this in their own terminal and paste the connection
     string there: `~/.fusionclaw/bin/fusionclaw connect` (hidden input, saved chmod 600).
     Never ask them to paste a secret into chat, and never echo it.
   - Run `~/.fusionclaw/bin/fusionclaw db-init` to create the tables.
5. Run `~/.fusionclaw/bin/fusionclaw doctor` until the database shows reachable.
6. Tell the owner to restart this agent so the fusionclaw MCP server loads.
7. Optional: import a leads CSV with db_leads_bulk_create (show 3 sample rows
   first), then run the fusionclaw-daily-brief skill once.
FCEOF
  ;;
  fusionclaw-daily-brief) cat <<'FCEOF'
---
name: fusionclaw-daily-brief
description: Morning business brief from FusionClaw data. Use when the owner asks what is going on today, for a daily or morning brief, or how the business is doing.
---

# Daily brief

1. Read BUSINESS.md and PLAYBOOK.md in ~/.fusionclaw/brain.
2. Pull, read-only:
   - analytics_dashboard
   - db_invoices_list with status overdue, and invoices due in the next 7 days
   - db_tasks_list due today or overdue
   - db_leads_list for new leads (last 2 days) and leads with no touch in 7+ days
3. Write the brief, plain and short, in this order:
   - Money: collected this week, owed, overdue (names and amounts)
   - Today: jobs and tasks
   - Leads: new, going cold (who, how long)
   - Three moves for today, each one line, with who and what
4. Save it to ~/.fusionclaw/brain/briefs/YYYY-MM-DD.md and show it.
Numbers come from the tools only. If a tool fails, say which and why.
FCEOF
  ;;
  fusionclaw-pipeline) cat <<'FCEOF'
---
name: fusionclaw-pipeline
description: Work the sales pipeline in FusionClaw. Use for lead follow-ups, stale or cold leads, moving deals between stages, or drafting follow-up emails and texts.
---

# Pipeline

1. analytics_leads_pipeline for the stage counts; db_leads_list for leads with
   no contact in the PLAYBOOK window (default: new lead 1 day, quote 3 days).
2. For each lead worth a touch, draft a follow-up in the owner's voice (short,
   specific to the job, one clear ask). Drafts only.
3. Show the owner the list: lead, last touch, stage, draft. They pick.
4. After the owner says a message went out, update the lead with
   db_leads_update (stage, last contact, a one-line note) and add a task with
   db_tasks_create for the next touch.
Never send anything yourself unless the owner explicitly tells you to send that exact draft.
FCEOF
  ;;
  fusionclaw-cash) cat <<'FCEOF'
---
name: fusionclaw-cash
description: Cash and books in FusionClaw. Use for overdue invoices, invoice chasing, creating invoices, logging expenses, or a profit and loss snapshot.
---

# Cash

- Overdue: db_invoices_list with status overdue. Draft a reminder per PLAYBOOK
  (friendly at 1 day, firm at 7, final at 14). Drafts only, owner approves.
- New invoice: confirm client, line items and due date with the owner, then
  db_invoices_create. Read it back with db_invoices_get.
- Expenses: db_expenses_create or db_expenses_bulk_create from a receipt list
  or CSV; show a 3-row preview first.
- P&L snapshot: query_aggregate on invoices (paid) and expenses for the period;
  report revenue, expenses, profit, and the top 3 expense categories.
Never change an amount or mark something paid without the owner's OK.
FCEOF
  ;;
  esac
}

fc_write_skills() {
  local root name t
  for root in "$HOME/.claude/skills" "$HOME/.agents/skills"; do
    for name in $FC_SKILLS; do
      t="$(mktemp)"; fc_skill_body "$name" > "$t"
      fc_put "$t" "$root/$name/SKILL.md"
      t="$(mktemp)"; printf 'Installed by FusionClaw. Removed by: fusionclaw uninstall\n' > "$t"
      fc_put "$t" "$root/$name/.fusionclaw-managed"
      fc_manifest_add "skill $root/$name"
    done
  done
}

fc_instructions_body() {
  cat <<'FCEOF'
## FusionClaw (business brain + data)
This machine has FusionClaw. For any business task (customers, leads, jobs,
tasks, invoices, expenses, reports):
- Read ~/.fusionclaw/brain/BUSINESS.md and PLAYBOOK.md first; PLAYBOOK rules win.
- Business data is in the `fusionclaw` MCP server (db_<table>_list/_get/_create/_update,
  analytics_dashboard, query_aggregate, fusionclaw_whoami). Read before you write.
- Skills: fusionclaw, fusionclaw-onboard, fusionclaw-daily-brief, fusionclaw-pipeline, fusionclaw-cash.
- Append durable facts to ~/.fusionclaw/brain/MEMORY.md (one dated line).
- Broken? Run ~/.fusionclaw/bin/fusionclaw doctor.
- Never send customer messages, delete records or change money without the owner's OK.
FCEOF
}

fc_write_instructions() {
  local body
  body="$(mktemp)"; fc_instructions_body > "$body"
  fc_block "$HOME/.claude/CLAUDE.md" "$body" html
  if [ -d "$HOME/.codex" ]; then fc_block "$HOME/.codex/AGENTS.md" "$body" html; fi
  if [ -d "$HOME/.gemini" ]; then fc_block "$HOME/.gemini/GEMINI.md" "$body" html; fi
  rm -f "$body"
}

fc_write_path() {
  local body rc
  body="$(mktemp)"
  printf '%s\n' 'export PATH="$HOME/.fusionclaw/bin:$PATH"' > "$body"
  if [ -f "$HOME/.zshrc" ] || [ "$FC_OS" = "Darwin" ]; then fc_block "$HOME/.zshrc" "$body" hash; fi
  if [ -f "$HOME/.bashrc" ] || [ "$FC_OS" != "Darwin" ]; then fc_block "$HOME/.bashrc" "$body" hash; fi
  rm -f "$body"
}

# ---------------------------------------------------------------- the MCP server

fc_fetch_app() {
  mkdir -p "$FC_HOME"
  if [ -d "$FC_APP/.git" ] && command -v git >/dev/null 2>&1; then
    fc_say "updating FusionClaw source ($FC_REF)"
    git -C "$FC_APP" fetch -q --depth 1 origin "$FC_REF" && git -C "$FC_APP" checkout -q -B "fc-local" FETCH_HEAD
  elif [ -d "$FC_APP/mcp-server" ]; then
    fc_same "FusionClaw source present (not a git checkout; leaving it)"
  elif command -v git >/dev/null 2>&1; then
    fc_say "downloading FusionClaw source ($FC_REF)"
    git clone -q --depth 1 --branch "$FC_REF" "$FC_REPO.git" "$FC_APP"
  else
    fc_say "downloading FusionClaw source tarball ($FC_REF)"
    mkdir -p "$FC_APP"
    curl -fsSL "$FC_REPO/archive/$FC_REF.tar.gz" | tar -xz -C "$FC_APP" --strip-components 1
  fi
  fc_manifest_add "dir $FC_APP"
}

fc_build_mcp() {
  local d="$FC_APP/mcp-server" rev stamp
  rev="$(git -C "$FC_APP" rev-parse HEAD 2>/dev/null || echo tarball)"
  stamp="$d/.fusionclaw-built"
  if [ -f "$d/dist/index.js" ] && [ -f "$stamp" ] && [ "$(cat "$stamp")" = "$rev" ]; then
    fc_same "MCP server already built ($(printf '%s' "$rev" | cut -c1-7))"; return 0
  fi
  fc_say "building the MCP server (npm install + tsc, about a minute)"
  ( cd "$d" && npm_config_update_notifier=false npm install --no-audit --no-fund --loglevel=error >/dev/null && npm run -s build >/dev/null )
  printf '%s' "$rev" > "$stamp"
  fc_ok "built MCP server ($(printf '%s' "$rev" | cut -c1-7))"
  FC_CHANGED=$((FC_CHANGED + 1))
}

fc_mint_key() {
  if [ -n "$(fc_env_get FUSIONCLAW_MCP_KEY)" ] && [ -f "$FC_KEYS" ]; then
    fc_same "agent key already minted (token in $(fc_short "$FC_ENV"), hash in $(fc_short "$FC_KEYS"))"; return 0
  fi
  local scopes token
  scopes="${FUSIONCLAW_SCOPES:-read:*,write:*}"
  token="$(FC_KEYS_PATH="$FC_KEYS" FC_SCOPES="$scopes" FC_NAME="$(id -un 2>/dev/null || echo owner)-agent" \
    node --input-type=module -e '
      import fs from "node:fs";
      import { pathToFileURL } from "node:url";
      const { mintKey } = await import(pathToFileURL(process.argv[1]).href);
      const scopes = process.env.FC_SCOPES.split(",").map(s => s.trim()).filter(Boolean);
      const { token, record } = mintKey(process.env.FC_NAME, scopes);
      const p = process.env.FC_KEYS_PATH;
      let arr = [];
      try { arr = JSON.parse(fs.readFileSync(p, "utf8")); } catch {}
      arr.push({ id: record.id, name: record.name, secretHash: record.secretHash, scopes: record.scopes });
      fs.writeFileSync(p, JSON.stringify(arr, null, 2) + "\n", { mode: 0o600 });
      process.stdout.write(token);
    ' "$FC_APP/mcp-server/dist/security/keys.js")"
  chmod 600 "$FC_KEYS"
  fc_env_set FUSIONCLAW_MCP_KEY "$token"
  fc_env_set FUSIONCLAW_MCP_KEYS_FILE "$FC_KEYS"
  fc_ok "minted agent key with scopes $scopes (hash in $(fc_short "$FC_KEYS"))"
  fc_manifest_add "file $FC_KEYS"
}

fc_write_bin() {
  local t
  mkdir -p "$FC_BIN"
  t="$(mktemp)"; cat > "$t" <<'FCEOF'
#!/usr/bin/env bash
# FusionClaw MCP launcher: loads ~/.fusionclaw/env (your keys, chmod 600) and starts the stdio server.
set -eu
FC_HOME="${FUSIONCLAW_HOME:-$HOME/.fusionclaw}"
if [ -f "$FC_HOME/env" ]; then set -a; . "$FC_HOME/env"; set +a; fi
exec node "$FC_HOME/app/mcp-server/dist/index.js" "$@"
FCEOF
  fc_put "$t" "$FC_BIN/fusionclaw-mcp" 755
  # The CLI is this same script, so status, update and uninstall work offline.
  t="$(mktemp)"
  {
    printf '#!/usr/bin/env bash\n# FusionClaw CLI. Generated by install.sh; rerun the installer to refresh.\nset -eu\n'
    declare -f
    printf 'fc_init\nfc_cli "$@"\n'
  } > "$t"
  fc_put "$t" "$FC_BIN/fusionclaw" 755
}

fc_mcp_json_merge() {
  local file="$1" tmp st
  tmp="$(mktemp)"
  st="$(FC_FILE="$file" FC_CMD="$FC_BIN/fusionclaw-mcp" FC_OUT="$tmp" node -e '
    const fs = require("fs");
    const f = process.env.FC_FILE;
    let j = {};
    if (fs.existsSync(f)) { const s = fs.readFileSync(f, "utf8").trim(); if (s) j = JSON.parse(s); }
    j.mcpServers = j.mcpServers || {};
    const want = { type: "stdio", command: process.env.FC_CMD, args: [], env: {} };
    const cur = j.mcpServers.fusionclaw;
    if (cur && cur.command && cur.command !== want.command) { process.stdout.write("foreign"); process.exit(0); }
    j.mcpServers.fusionclaw = want;
    fs.writeFileSync(process.env.FC_OUT, JSON.stringify(j, null, 2) + "\n");
    process.stdout.write("ok");
  ' 2>/dev/null || echo bad)"
  case "$st" in
    ok) fc_put "$tmp" "$file"; fc_manifest_add "mcpjson $file" ;;
    foreign) fc_warn "$(fc_short "$file") already has a different fusionclaw server; left it alone"; rm -f "$tmp" ;;
    *) fc_warn "could not parse $(fc_short "$file"); left it alone"; rm -f "$tmp" ;;
  esac
}

fc_register_mcp() {
  if command -v claude >/dev/null 2>&1; then
    if claude mcp get fusionclaw >/dev/null 2>&1; then fc_same "Claude Code already has the fusionclaw MCP server"
    elif claude mcp add --scope user fusionclaw -- "$FC_BIN/fusionclaw-mcp" >/dev/null 2>&1; then fc_ok "registered fusionclaw MCP server in Claude Code"
    else fc_mcp_json_merge "$HOME/.claude.json"; fi
    fc_manifest_add "claudecli fusionclaw"
  else
    fc_mcp_json_merge "$HOME/.claude.json"
  fi
  if [ -d "$HOME/.cursor" ]; then fc_mcp_json_merge "$HOME/.cursor/mcp.json"; fi
  if [ -d "$HOME/.codex" ]; then
    if [ -f "$HOME/.codex/config.toml" ] && grep -q '^\[mcp_servers\.fusionclaw\]' "$HOME/.codex/config.toml" \
       && ! grep -qF "# $FC_BEGIN" "$HOME/.codex/config.toml"; then
      fc_warn "~/.codex/config.toml already defines mcp_servers.fusionclaw; left it alone"
    else
      local body; body="$(mktemp)"
      printf '[mcp_servers.fusionclaw]\ncommand = "%s"\nargs = []\n' "$FC_BIN/fusionclaw-mcp" > "$body"
      fc_block "$HOME/.codex/config.toml" "$body" hash
      rm -f "$body"
    fi
  fi
}

# ---------------------------------------------------------------- commands

fc_status() {
  local db key mcp
  db="missing (run: fusionclaw connect)"; [ -n "$(fc_env_get DATABASE_URL)" ] && db="saved"
  key="missing"; [ -n "$(fc_env_get FUSIONCLAW_MCP_KEY)" ] && key="saved"
  mcp="not built (needs Node 20+)"; [ -f "$FC_APP/mcp-server/dist/index.js" ] && mcp="built"
  printf '\n  FusionClaw %s at %s\n' "$FC_VERSION" "$(fc_short "$FC_HOME")"
  printf '    brain        %s\n' "$(fc_short "$FC_BRAIN")"
  printf '    skills       %s\n' "$FC_SKILLS"
  printf '    MCP server   %s\n' "$mcp"
  printf '    DATABASE_URL %s\n' "$db"
  printf '    agent key    %s\n' "$key"
}

fc_connect() {
  local url=""
  if fc_can_prompt; then
    printf '  Paste your Postgres connection string (hidden, Enter to skip): ' > /dev/tty
    IFS= read -r -s url < /dev/tty || true
    printf '\n' > /dev/tty
  fi
  [ -n "$url" ] || url="${DATABASE_URL:-}"
  if [ -z "$url" ]; then fc_warn "no DATABASE_URL given. Run: DATABASE_URL='postgres://...' fusionclaw connect"; return 0; fi
  if [ -n "$(fc_env_get DATABASE_URL)" ]; then
    local tmp; tmp="$(mktemp)"; grep -v '^export DATABASE_URL=' "$FC_ENV" > "$tmp" || true
    fc_backup "$FC_ENV"; cat "$tmp" > "$FC_ENV"; rm -f "$tmp"
  fi
  fc_env_set DATABASE_URL "$url"
}

fc_db_init() {
  local url
  url="$(fc_env_get DATABASE_URL)"
  [ -n "$url" ] || { fc_warn "DATABASE_URL is not saved yet. Run: fusionclaw connect"; return 1; }
  fc_say "installing schema tools in $(fc_short "$FC_APP") (first run takes a few minutes)"
  ( cd "$FC_APP" && { [ -d node_modules/drizzle-kit ] || npm install --no-audit --no-fund --loglevel=error >/dev/null; } )
  ( cd "$FC_APP" && DATABASE_URL="$url" npx --no-install drizzle-kit push --force )
  fc_ok "schema pushed"
}

fc_cli() {
  local cmd="${1:-help}"
  case "$cmd" in
    status) fc_status ;;
    doctor) fc_status; printf '\n'; if [ -x "$FC_BIN/fusionclaw-mcp" ] && [ -f "$FC_APP/mcp-server/dist/index.js" ]; then "$FC_BIN/fusionclaw-mcp" doctor; fi ;;
    connect) fc_connect ;;
    db-init) fc_db_init ;;
    dashboard)
      [ -n "$(fc_env_get DATABASE_URL)" ] || { fc_warn "connect a database first: fusionclaw connect"; return 1; }
      ( cd "$FC_APP" && { [ -d node_modules/next ] || npm install --no-audit --no-fund --loglevel=error >/dev/null; } )
      ( cd "$FC_APP" && set -a && . "$FC_ENV" && set +a && npx --no-install next dev ) ;;
    update) curl -fsSL "$FC_URL/install.sh" | bash ;;
    install) fc_install ;;
    uninstall) fc_uninstall ;;
    version|--version) printf '%s\n' "$FC_VERSION" ;;
    *) cat <<'FCEOF'
fusionclaw <command>
  status      what is installed and what is missing
  doctor      status plus the MCP server's own checks (database reachable?)
  connect     save your DATABASE_URL to ~/.fusionclaw/env (prompted, hidden)
  db-init     create the FusionClaw tables in that database
  dashboard   run the FusionClaw web app locally on http://localhost:3000
  update      rerun the latest installer from fusionclaw.app
  uninstall   remove everything FusionClaw added; keeps your brain, env and backups
FCEOF
    ;;
  esac
}

fc_uninstall() {
  printf '\n  FusionClaw uninstall\n\n'
  if [ ! -f "$FC_MANIFEST" ]; then fc_warn "nothing to undo (no $(fc_short "$FC_MANIFEST"))"; return 0; fi
  local kind a b f
  while IFS=' ' read -r kind a b; do
    case "$kind" in
      block) fc_unblock "$b" "$a" ;;
      skill)
        if [ -f "$a/.fusionclaw-managed" ]; then
          for f in "$a/SKILL.md" "$a/.fusionclaw-managed"; do if [ -f "$f" ]; then fc_backup "$f"; rm -f "$f"; fi; done
          if rmdir "$a" 2>/dev/null; then fc_ok "removed skill $(fc_short "$a")"; else fc_warn "kept $(fc_short "$a") (it has your own files)"; fi
        fi ;;
      mcpjson)
        if [ -f "$a" ]; then
          fc_backup "$a"
          FC_FILE="$a" node -e '
            const fs = require("fs"); const f = process.env.FC_FILE;
            const j = JSON.parse(fs.readFileSync(f, "utf8"));
            if (j.mcpServers && j.mcpServers.fusionclaw) { delete j.mcpServers.fusionclaw; fs.writeFileSync(f, JSON.stringify(j, null, 2) + "\n"); }
          ' && fc_ok "removed fusionclaw MCP entry from $(fc_short "$a")"
        fi ;;
      claudecli)
        if command -v claude >/dev/null 2>&1 && claude mcp remove --scope user fusionclaw >/dev/null 2>&1; then fc_ok "removed fusionclaw from Claude Code"; fi ;;
    esac
  done < "$FC_MANIFEST"
  for f in "$FC_BIN/fusionclaw-mcp" "$FC_BIN/fusionclaw"; do if [ -f "$f" ]; then rm -f "$f"; fi; done
  rmdir "$FC_BIN" 2>/dev/null || true
  mkdir -p "$FC_HOME/backups"
  if [ -d "$FC_APP" ]; then mv "$FC_APP" "$FC_HOME/backups/app-$FC_TS"; fc_ok "moved app source to $(fc_short "$FC_HOME/backups/app-$FC_TS")"; fi
  mv "$FC_MANIFEST" "$FC_HOME/backups/manifest-$FC_TS.txt"
  printf '\n  Done. Kept for you: %s, %s, %s.\n' "$(fc_short "$FC_BRAIN")" "$(fc_short "$FC_ENV")" "$(fc_short "$FC_HOME/backups")"
  printf '  Delete %s yourself if you want those gone too.\n\n' "$(fc_short "$FC_HOME")"
}

fc_install() {
  printf '\n  FusionClaw %s: building out your agent\n  home %s, os %s\n\n' "$FC_VERSION" "$(fc_short "$FC_HOME")" "$FC_OS"
  if [ "$(id -u 2>/dev/null || echo 1)" = "0" ] && [ -z "${FUSIONCLAW_ALLOW_ROOT:-}" ]; then
    fc_warn "running as root. FusionClaw installs per user; rerun as your normal user (or set FUSIONCLAW_ALLOW_ROOT=1)."
    return 1
  fi
  mkdir -p "$FC_HOME"; chmod 700 "$FC_HOME"
  touch "$FC_ENV"; chmod 600 "$FC_ENV"
  fc_say "brain"; fc_write_brain
  fc_say "skills"; fc_write_skills
  fc_say "agent instructions"; fc_write_instructions
  fc_say "shell PATH"; fc_write_path
  fc_say "keys from your environment"
  fc_env_set DATABASE_URL "${DATABASE_URL:-}"
  fc_env_set OPENROUTER_API_KEY "${OPENROUTER_API_KEY:-}"
  local mcp="skipped"
  if [ -n "${FUSIONCLAW_SKIP_MCP:-}" ]; then
    fc_warn "FUSIONCLAW_SKIP_MCP set: skipping the MCP server"
  elif ! fc_node_ok; then
    fc_warn "Node 20+ not found: skipped the MCP server. Install Node (https://nodejs.org) and rerun."
  elif ! command -v npm >/dev/null 2>&1; then
    fc_warn "npm not found: skipped the MCP server"
  else
    fc_say "MCP server"; fc_fetch_app; fc_build_mcp; fc_mint_key
    mcp="built"
  fi
  fc_say "commands"; fc_write_bin
  if [ "$mcp" = "built" ]; then fc_say "MCP registration"; fc_register_mcp; fi
  if [ -z "$(fc_env_get DATABASE_URL)" ] && fc_can_prompt; then
    printf '\n'; fc_say "optional: connect your database now (free Neon Postgres works)"; fc_connect
  fi
  fc_status
  printf '\n  %s change(s) this run.' "$FC_CHANGED"
  if [ -d "$FC_BACKUP" ]; then printf ' Backups: %s' "$(fc_short "$FC_BACKUP")"; fi
  cat <<'FCEOF'


  Next:
    1. Open a new terminal (or: export PATH="$HOME/.fusionclaw/bin:$PATH")
    2. Restart your agent (Claude Code, Codex, Cursor) so it loads the fusionclaw MCP server
    3. Tell your agent: "Run the fusionclaw-onboard skill."
  Undo any time: fusionclaw uninstall

FCEOF
}

fc_main() {
  fc_init
  case "${1:-}" in
    --uninstall|uninstall) fc_uninstall ;;
    --help|-h|help) fc_cli help ;;
    *) fc_install ;;
  esac
}

fc_main "$@"
