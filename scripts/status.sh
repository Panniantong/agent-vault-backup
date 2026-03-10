#!/usr/bin/env bash
# Agent Vault - Status Check
set -euo pipefail

VAULT_DIR="${AGENT_VAULT_DIR:-$HOME/.openclaw/vault}"
STATUS_FILE="$VAULT_DIR/.sync-status.json"

if [ ! -f "$STATUS_FILE" ]; then
  echo "❌ Agent Vault status file not found."
  echo "   Expected: $STATUS_FILE"
  echo "   Is Agent Vault installed? Run install.sh first."
  exit 1
fi

# Parse status
status=$(python3 -c "import json; d=json.load(open('$STATUS_FILE')); print(d.get('status','unknown'))" 2>/dev/null || echo "unknown")
sync_time=$(python3 -c "import json; d=json.load(open('$STATUS_FILE')); print(d.get('time','unknown'))" 2>/dev/null || echo "unknown")
file_count=$(python3 -c "import json; d=json.load(open('$STATUS_FILE')); print(d.get('files',0))" 2>/dev/null || echo "?")
error=$(python3 -c "import json; d=json.load(open('$STATUS_FILE')); print(d.get('error') or 'none')" 2>/dev/null || echo "unknown")

# Check cron
cron_active="no"
if crontab -l 2>/dev/null | grep -q "vault/sync.sh"; then
  cron_active="yes"
fi

# Check git remote
repo_url="unknown"
if [ -d "$VAULT_DIR/.git" ]; then
  repo_url=$(cd "$VAULT_DIR" && git remote get-url origin 2>/dev/null || echo "not configured")
fi

# Calculate time since last sync
if command -v python3 &>/dev/null && [ "$sync_time" != "unknown" ]; then
  minutes_ago=$(python3 -c "
from datetime import datetime, timezone
import re
t = '$sync_time'
# Remove timezone for parsing
try:
    dt = datetime.fromisoformat(t)
    if dt.tzinfo is None:
        dt = dt.replace(tzinfo=timezone.utc)
    diff = datetime.now(timezone.utc) - dt
    print(int(diff.total_seconds() / 60))
except:
    print('?')
" 2>/dev/null || echo "?")
else
  minutes_ago="?"
fi

# Output
echo "🔐 Agent Vault Status"
echo "═══════════════════════"
echo ""

if [ "$status" = "ok" ]; then
  echo "  Status:     ✅ OK"
else
  echo "  Status:     ❌ $status"
fi

echo "  Last sync:  $sync_time ($minutes_ago min ago)"
echo "  Files:      $file_count changed"
echo "  Cron:       $cron_active"
echo "  Repo:       $repo_url"
echo "  Vault:      $VAULT_DIR"

if [ "$error" != "none" ]; then
  echo ""
  echo "  ⚠️  Error: $error"
fi

# Warn if sync is stale (>2 hours)
if [ "$minutes_ago" != "?" ] && [ "$minutes_ago" -gt 120 ]; then
  echo ""
  echo "  ⚠️  Last sync was over 2 hours ago. The cron job may not be running."
fi
