#!/usr/bin/env bash
# Agent Vault - Uninstaller
set -euo pipefail

VAULT_DIR="${AGENT_VAULT_DIR:-$HOME/.openclaw/vault}"

echo "🔐 Agent Vault Uninstaller"
echo "=========================="
echo ""

# Remove cron job
echo "⏰ Removing cron job..."
if crontab -l 2>/dev/null | grep -q "vault/sync.sh"; then
  crontab -l 2>/dev/null | grep -v "vault/sync.sh" | crontab -
  echo "   ✅ Cron job removed"
else
  echo "   ℹ️  No cron job found"
fi

# Remove lock file
rm -f /tmp/agent-vault-sync.lock

echo ""
echo "✅ Agent Vault cron job has been removed."
echo "   Automated syncing is stopped."
echo ""
echo "📦 Local vault data is preserved at: $VAULT_DIR"
echo "   To delete it: rm -rf $VAULT_DIR"
echo ""
echo "🔗 GitHub repository is NOT deleted."
echo "   Delete it manually at GitHub if desired."
