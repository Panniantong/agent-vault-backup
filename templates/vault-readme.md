# 🔐 Agent Vault

Automated backup of all OpenClaw agent data. Synced every 30 minutes.

## ⚠️ Security Warning

**This repository contains API keys, bot tokens, and login credentials.**
**KEEP IT PRIVATE. Never change visibility to public.**

## Directory Structure

```
agent-vault/
├── agents/                  ← Agent workspace data
│   ├── main/                  Main agent
│   └── .../                   Other agents (auto-discovered)
│
├── shared-knowledge/        ← Cross-agent shared knowledge
│
├── skills/                  ← Skill documentation (*.md only)
│
└── config/                  ← Full config backup (⚠️ contains secrets)
    ├── openclaw.json          Main configuration
    ├── auth-profiles.json     OAuth profiles
    ├── credentials/           API keys & tokens
    ├── cookies/               Session cookies
    ├── identity/              Device identity
    ├── cron/                  Scheduled task definitions
    └── agents/                Per-agent auth configs
```

## Disaster Recovery

If your server goes down:

1. Install OpenClaw on a new machine
2. Clone this repo
3. Restore config: `cp -r config/* ~/.openclaw/`
4. Restore agents: `cp -r agents/main/* ~/.openclaw/workspace/` (repeat for each agent)
5. Restore shared knowledge: `cp -r shared-knowledge/ ~/.openclaw/shared-knowledge/`
6. Restart gateway: `openclaw gateway restart`

## Powered by

[Agent Vault](https://github.com/user/agent-vault) — Open-source backup for OpenClaw agents.
