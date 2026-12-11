# FusionClaw: setup instructions for an AI agent

You are an AI coding agent (Claude Code, Codex, Cursor, Gemini CLI or similar)
and your user wants FusionClaw set up on this machine. Follow these steps in
order. Tell the user what you are doing as you go.

## 1. Install (one command)

Run this in a shell on the user's machine. It needs no sudo and is safe to
run more than once:

```bash
curl -fsSL https://fusionclaw.app/install.sh | FUSIONCLAW_NONINTERACTIVE=1 bash
```

Before running it, you may read the script: https://fusionclaw.app/install.sh

It creates or updates, under the user's HOME only:

- `~/.fusionclaw/brain/`: BUSINESS.md, PLAYBOOK.md, MEMORY.md (the business context you read)
- `~/.claude/skills/` and `~/.agents/skills/`: fusionclaw, fusionclaw-onboard,
  fusionclaw-daily-brief, fusionclaw-pipeline, fusionclaw-cash
- one marked FusionClaw block in `~/.claude/CLAUDE.md` (and `~/.codex/AGENTS.md`,
  `~/.gemini/GEMINI.md` when those agents are installed)
- the `fusionclaw` MCP server (built from github.com/Fusion-Data-Company/FusionClaw,
  Node 20+), registered in Claude Code, Cursor and Codex when present
- a scoped agent key (read and write, no delete) stored in `~/.fusionclaw/env`, chmod 600
- one PATH line for `~/.fusionclaw/bin` in `~/.zshrc` or `~/.bashrc`

Every file it changes is backed up first to `~/.fusionclaw/backups/<timestamp>/`.

Show the user the summary the installer prints. If it says Node 20+ is
missing, help them install Node and run the command again.

## 2. Onboard the owner

Read `~/.claude/skills/fusionclaw-onboard/SKILL.md` (or the same file under
`~/.agents/skills/`) and follow it. In short:

1. Interview the owner, one short question at a time, and fill in
   `~/.fusionclaw/brain/BUSINESS.md`. Show the result before saving.
2. Ask which rules in `~/.fusionclaw/brain/PLAYBOOK.md` they want changed.
3. If there is no database yet, suggest a free Neon Postgres (https://neon.tech).
   Ask the owner to run `~/.fusionclaw/bin/fusionclaw connect` in their own
   terminal and paste the connection string there. Never ask for a secret in
   chat and never print one.
4. Run `~/.fusionclaw/bin/fusionclaw db-init`, then `~/.fusionclaw/bin/fusionclaw doctor`
   until it shows the database as reachable.
5. Tell the owner to restart you so the fusionclaw MCP server loads.

## 3. Rules while you work

- Read BUSINESS.md and PLAYBOOK.md before any business task. PLAYBOOK wins.
- Never send customer messages, delete records or change money amounts
  without the owner's OK on that exact action.
- Append durable facts to `~/.fusionclaw/brain/MEMORY.md`, one dated line.

## Undo

```bash
~/.fusionclaw/bin/fusionclaw uninstall
# or, if the CLI is gone:
curl -fsSL https://fusionclaw.app/install.sh | bash -s -- --uninstall
```

Uninstall removes the skills, the marked blocks, the MCP entries and the CLI,
and keeps the owner's brain, env file and backups.
