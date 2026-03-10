# 🔐 Agent Vault

> One sentence to your AI agent. Automatic backups forever.

[中文](../README.md) · [Quick Start](#quick-start) · [How It Works](#how-it-works) · [Disaster Recovery](#disaster-recovery)

---

You spent weeks training your AI agents — memories, preferences, project knowledge, custom configs, cron jobs, API keys...

Then one day: **server crashes.** Disk fails. VPS expires. Accidental `rm -rf`.

Everything gone. Start from zero.

---

### Existing backup options fall short

| | `openclaw backup` | tar.gz scripts | **Agent Vault** |
|---|---|---|---|
| Storage | 📁 Same server | 📁 Same server | ☁️ **GitHub (off-site)** |
| Server dies | ❌ Backup dies too | ❌ Backup dies too | ✅ **Clone & restore** |
| Automation | Manual | DIY cron setup | ✅ **One sentence** |
| Size | ~500MB each | ~500MB each | **~20MB total** |
| History | ❌ | ❌ | ✅ **Full Git history** |
| Incremental | ❌ Full each time | ❌ Full each time | ✅ **Changes only** |
| Browsable | Must extract | Must extract | ✅ **GitHub / Obsidian** |

Agent Vault turns backup into one sentence:

## Quick Start

Copy this to your AI agent (OpenClaw, Claude Code, Cursor, etc.):

```
Set up Agent Vault: https://raw.githubusercontent.com/Panniantong/agent-vault-backup/main/docs/install.md
```

**That's it.** Your agent handles everything:

```
🔍 Checking environment... Git ✓  rsync ✓
🔑 GitHub CLI logged in, creating private repo... ✓
🔧 Deploying sync script (found 4 agents)... ✓
⏰ Setting up cron job (every 30 min)... ✓
🚀 First sync complete — 47 files pushed
✅ Agent Vault is active!
```

From now on, every 30 minutes, all your agent data syncs to a private GitHub repo.

### No GitHub CLI?

No problem. The agent auto-detects your environment:

- ✅ `gh` CLI logged in → **Fully automatic**
- ✅ SSH key configured → Agent asks you to create a private repo, give the URL
- ✅ Nothing set up → Agent guides you through SSH key setup (3 commands)

## What Gets Backed Up

| Category | Contents | Details |
|---|---|---|
| 🧠 **Agent memories** | SOUL.md, MEMORY.md, memory/, drafts/ | All agent workspaces |
| 📚 **Shared knowledge** | shared-knowledge/ | Cross-agent knowledge base |
| 🛠️ **Skill docs** | skills/*.md | Custom skill documentation |
| ⚙️ **Full config** | openclaw.json, cron jobs | Main config + schedules |
| 🔑 **Credentials** | API keys, tokens, cookies | Required for disaster recovery |

**New agents are automatically included** — the sync script discovers all workspaces on each run.

## Daily Usage

After setup, your agent understands these commands:

| You say | What happens |
|---|---|
| "backup status" | Check last sync time and health |
| "sync now" | Trigger a manual sync |
| "stop backup" | Remove the cron job |

## How It Works

```
System cron (every 30 min)
    ↓
sync.sh scans ~/.openclaw/workspace*
    ↓
Copies .md + .json files to local vault
    ↓
git add → commit → push
    ↓
GitHub private repo (off-site backup)
```

### Why system cron instead of OpenClaw cron?

Because **when OpenClaw is down, that's when you need backups the most.** System cron runs independently of the OpenClaw Gateway.

### Why only .md and .json files?

Your agents' core assets are memory files (.md) and config (.json). Code, venv, node_modules can be reinstalled — they're not irreplaceable. This keeps backups at ~20MB instead of 500MB+.

## Disaster Recovery

Server down? Recover in 5 minutes:

```bash
# 1. Install OpenClaw on new machine
npm i -g openclaw

# 2. Clone your vault
git clone git@github.com:YOUR_USER/agent-vault.git ~/restore

# 3. Restore config
cp -r ~/restore/config/* ~/.openclaw/

# 4. Restore agent data
cp -r ~/restore/agents/main/* ~/.openclaw/workspace/
# Repeat for each agent...

# 5. Restore shared knowledge
cp -r ~/restore/shared-knowledge/ ~/.openclaw/shared-knowledge/

# 6. Start
openclaw gateway start
```

**Obsidian users:** Install [Obsidian Git](https://github.com/Vinzent03/obsidian-git), clone the repo, and browse all your agents' memories locally.

## ⚠️ Security

Agent Vault backups **contain sensitive data** (API keys, bot tokens, cookies).

- Default: creates a **private** repository
- If you provide a repo URL, the agent verifies it's private
- **Public repos are rejected** during setup
- ⚠️ **Never change the repository to public**

## Requirements

- `git` + `rsync` (pre-installed on most Linux servers)
- GitHub account (free tier — private repos are free)
- GitHub CLI (`gh`) for automatic setup, or SSH key for manual setup

## Uninstall

```
Stop automatic backup
```

The agent removes the cron job. Local vault data and the GitHub repo are preserved (delete manually if needed).

## Contributing

This project was born from managing 7 OpenClaw agents in production. If you're using OpenClaw, you're welcome to:

- ⭐ Star this project
- 🐛 Found a bug? Open an [Issue](https://github.com/Panniantong/agent-vault/issues)
- 🔧 Want a feature? Submit a PR

## License

MIT
