#!/usr/bin/env bash
# ============================================================
# Agent Vault - Installer
# Sets up automated Git-based backup for OpenClaw agents.
#
# Usage:
#   bash install.sh                          # Auto-detect (needs gh CLI)
#   bash install.sh --repo-url <git-url>     # Use existing repo
#   bash install.sh --check-only             # Just verify prerequisites
# ============================================================
set -euo pipefail

# ---- Defaults ----
VAULT_DIR="$HOME/.openclaw/vault"
OPENCLAW_DIR="$HOME/.openclaw"
REPO_URL=""
CHECK_ONLY=false
SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
SKILL_DIR="$(dirname "$SCRIPT_DIR")"

# ---- Parse args ----
while [[ $# -gt 0 ]]; do
  case $1 in
    --repo-url) REPO_URL="$2"; shift 2 ;;
    --vault-dir) VAULT_DIR="$2"; shift 2 ;;
    --openclaw-dir) OPENCLAW_DIR="$2"; shift 2 ;;
    --check-only) CHECK_ONLY=true; shift ;;
    *) echo "Unknown option: $1"; exit 1 ;;
  esac
done

# ---- Step 1: Prerequisites ----
echo "🔍 Checking prerequisites..."
errors=0

if ! command -v git &>/dev/null; then
  echo "   ❌ git not found (install: apt install git)"
  errors=$((errors + 1))
else
  echo "   ✅ git"
fi

if ! command -v rsync &>/dev/null; then
  echo "   ❌ rsync not found (install: apt install rsync)"
  errors=$((errors + 1))
else
  echo "   ✅ rsync"
fi

if [ ! -d "$OPENCLAW_DIR" ]; then
  echo "   ❌ OpenClaw directory not found: $OPENCLAW_DIR"
  errors=$((errors + 1))
else
  echo "   ✅ OpenClaw directory"
fi

# Count agents
agent_count=0
for ws in "$OPENCLAW_DIR"/workspace*; do
  [ -d "$ws" ] && agent_count=$((agent_count + 1))
done
echo "   📊 Found $agent_count agent workspace(s)"

if [ $errors -gt 0 ]; then
  echo ""
  echo "❌ Prerequisites check failed. Fix the issues above and retry."
  exit 1
fi

if [ "$CHECK_ONLY" = true ]; then
  echo ""
  echo "✅ All prerequisites met. Ready to install."
  exit 0
fi

# ---- Step 2: GitHub Repository ----
echo ""
echo "🔑 Setting up GitHub repository..."

if [ -n "$REPO_URL" ]; then
  echo "   Using provided repo: $REPO_URL"

elif command -v gh &>/dev/null && gh auth status &>/dev/null 2>&1; then
  echo "   GitHub CLI detected and logged in"
  GH_USER=$(gh api user -q '.login' 2>/dev/null || echo "")
  REPO_NAME="agent-vault"

  if gh repo view "${GH_USER}/${REPO_NAME}" &>/dev/null 2>&1; then
    echo "   Repository ${REPO_NAME} already exists"
    # Check if it's private
    is_private=$(gh repo view "${GH_USER}/${REPO_NAME}" --json isPrivate -q '.isPrivate' 2>/dev/null || echo "")
    if [ "$is_private" = "false" ]; then
      echo ""
      echo "   ⛔ Repository ${GH_USER}/${REPO_NAME} is PUBLIC!"
      echo "   Agent Vault contains sensitive credentials and MUST use a private repository."
      echo "   Please make it private at: https://github.com/${GH_USER}/${REPO_NAME}/settings"
      echo "   Then re-run this installer."
      exit 1
    fi
    REPO_URL=$(gh repo view "${GH_USER}/${REPO_NAME}" --json sshUrl -q '.sshUrl' 2>/dev/null \
      || gh repo view "${GH_USER}/${REPO_NAME}" --json url -q '.url')
  else
    echo "   Creating private repository: ${REPO_NAME}"
    gh repo create "$REPO_NAME" --private \
      --description "🔐 Agent Vault — Automated backup of OpenClaw agent data" \
      2>/dev/null
    REPO_URL=$(gh repo view "${GH_USER}/${REPO_NAME}" --json sshUrl -q '.sshUrl' 2>/dev/null \
      || gh repo view "${GH_USER}/${REPO_NAME}" --json url -q '.url')
  fi
  echo "   ✅ Repository: $REPO_URL"

else
  echo "   ❌ No repo URL provided and gh CLI not available."
  echo ""
  echo "   Two options:"
  echo ""
  echo "   Option A — Provide a repo URL:"
  echo "     1. Create a PRIVATE repo at https://github.com/new"
  echo "        Name: agent-vault | Visibility: Private"
  echo "     2. Re-run: bash $0 --repo-url git@github.com:YOUR_USER/agent-vault.git"
  echo ""
  echo "   Option B — Install GitHub CLI:"
  echo "     curl -fsSL https://cli.github.com/packages/githubcli-archive-keyring.gpg | sudo dd of=/usr/share/keyrings/githubcli-archive-keyring.gpg"
  echo "     echo 'deb [arch=\$(dpkg --print-architecture) signed-by=/usr/share/keyrings/githubcli-archive-keyring.gpg] https://cli.github.com/packages stable main' | sudo tee /etc/apt/sources.list.d/github-cli.list"
  echo "     sudo apt update && sudo apt install gh && gh auth login"
  echo "     Then re-run: bash $0"
  exit 1
fi

# ---- Step 3: Initialize vault directory ----
echo ""
echo "📦 Initializing vault..."

mkdir -p "$VAULT_DIR"

if [ -d "$VAULT_DIR/.git" ]; then
  echo "   Vault already initialized, updating remote..."
  cd "$VAULT_DIR"
  git remote set-url origin "$REPO_URL" 2>/dev/null || git remote add origin "$REPO_URL"
else
  cd "$VAULT_DIR"
  git init --quiet

  # Configure git
  git config user.name "Agent Vault"
  git config user.email "vault@openclaw.local"

  git remote add origin "$REPO_URL"

  # Create initial files from templates
  if [ -f "$SKILL_DIR/templates/vault-readme.md" ]; then
    cp "$SKILL_DIR/templates/vault-readme.md" "$VAULT_DIR/README.md"
  else
    echo "# 🔐 Agent Vault" > "$VAULT_DIR/README.md"
    echo "" >> "$VAULT_DIR/README.md"
    echo "Automated backup of OpenClaw agent data. Synced every 30 minutes." >> "$VAULT_DIR/README.md"
    echo "" >> "$VAULT_DIR/README.md"
    echo "⚠️ **This repository contains API keys and credentials. Keep it PRIVATE.**" >> "$VAULT_DIR/README.md"
  fi

  if [ -f "$SKILL_DIR/templates/.gitignore" ]; then
    cp "$SKILL_DIR/templates/.gitignore" "$VAULT_DIR/.gitignore"
  else
    cat > "$VAULT_DIR/.gitignore" <<'GITIGNORE'
*.sqlite
*.db
*.log
*.lock
node_modules/
__pycache__/
.venv/
venv/
*.pyc
GITIGNORE
  fi

  git add -A
  git commit -m "🔐 Initialize Agent Vault" --quiet
  git branch -M main
fi

echo "   ✅ Vault directory: $VAULT_DIR"

# ---- Step 4: Deploy sync script ----
echo ""
echo "🔧 Deploying sync script..."

cp "$SCRIPT_DIR/sync.sh" "$VAULT_DIR/sync.sh"
chmod +x "$VAULT_DIR/sync.sh"

# Write config file
cat > "$VAULT_DIR/.vault-config" <<EOF
VAULT_DIR="$VAULT_DIR"
OPENCLAW_DIR="$OPENCLAW_DIR"
EOF

echo "   ✅ Sync script deployed"

# ---- Step 5: Setup cron ----
echo ""
echo "⏰ Setting up automated sync..."

# Determine log path
if touch /var/log/agent-vault-sync.log 2>/dev/null; then
  LOG_PATH="/var/log/agent-vault-sync.log"
else
  LOG_PATH="$VAULT_DIR/sync.log"
fi

CRON_LINE="*/30 * * * * /bin/bash $VAULT_DIR/sync.sh >> $LOG_PATH 2>&1"

# Add to crontab (remove old entry first, then add)
(crontab -l 2>/dev/null | grep -v "agent-vault\|vault/sync.sh" || true; echo "$CRON_LINE") | crontab -

echo "   ✅ Cron job installed (every 30 minutes)"
echo "   📋 Log: $LOG_PATH"

# ---- Step 6: First sync ----
echo ""
echo "🚀 Running first sync..."

bash "$VAULT_DIR/sync.sh"

# Push
cd "$VAULT_DIR"
if git push -u origin main --force --quiet 2>&1; then
  file_count=$(git log --oneline -1 --stat | tail -1 | grep -oP '\d+ file' | grep -oP '\d+' || echo "?")
  echo ""
  echo "════════════════════════════════════════════"
  echo "✅ Agent Vault is now active!"
  echo "════════════════════════════════════════════"
  echo ""
  echo "  📦 Vault:     $VAULT_DIR"
  echo "  🔗 Repo:      $REPO_URL"
  echo "  ⏰ Schedule:  Every 30 minutes"
  echo "  📋 Log:       $LOG_PATH"
  echo "  🤖 Agents:    $agent_count workspace(s) synced"
  echo ""
  echo "  ⚠️  SECURITY WARNING"
  echo "  Your vault contains API keys, tokens, and credentials."
  echo "  The repository MUST remain PRIVATE."
  echo "  Never change it to public."
  echo ""
else
  echo ""
  echo "⚠️  Local setup complete but git push failed."
  echo "   Check your Git authentication and try:"
  echo "   cd $VAULT_DIR && git push -u origin main"
  exit 1
fi
