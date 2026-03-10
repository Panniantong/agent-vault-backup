#!/usr/bin/env bash
# ============================================================
# Agent Vault - Sync Script
# Syncs all OpenClaw agent workspaces + config to Git vault.
# Designed to run via system cron every 30 minutes.
# ============================================================
set -euo pipefail

# ---- Load config ----
SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
CONFIG_FILE="$SCRIPT_DIR/.vault-config"

if [ -f "$CONFIG_FILE" ]; then
  source "$CONFIG_FILE"
else
  VAULT_DIR="${AGENT_VAULT_DIR:-$HOME/.openclaw/vault}"
  OPENCLAW_DIR="${OPENCLAW_DIR:-$HOME/.openclaw}"
fi

STATUS_FILE="$VAULT_DIR/.sync-status.json"
LOCK_FILE="/tmp/agent-vault-sync.lock"

# ---- Prevent concurrent runs ----
if [ -f "$LOCK_FILE" ]; then
  pid=$(cat "$LOCK_FILE" 2>/dev/null || true)
  if kill -0 "$pid" 2>/dev/null; then
    echo "Sync already running (pid $pid), skipping."
    exit 0
  fi
fi
echo $$ > "$LOCK_FILE"
trap 'rm -f "$LOCK_FILE"' EXIT

# ---- Sync functions ----
sync_workspace() {
  local agent_id="$1"
  local src="$2"
  local dst="${VAULT_DIR}/agents/${agent_id}"

  mkdir -p "$dst"

  # 1) Top-level MD files
  find "$src" -maxdepth 1 -name "*.md" -exec cp -u {} "$dst/" \;

  # 2) Standard directories (memory, drafts, docs, etc.)
  for subdir in memory drafts docs reports procedures tasks; do
    if [ -d "$src/$subdir" ]; then
      mkdir -p "$dst/$subdir"
      rsync -a --delete \
        --include='*/' \
        --include='*.md' \
        --include='*.json' \
        --exclude='*' \
        "$src/$subdir/" "$dst/$subdir/"
    fi
  done

  # 3) Other project dirs with .md files (skip junk)
  find "$src" -maxdepth 1 -type d \
    ! -name "$(basename "$src")" \
    ! -name "memory" ! -name "drafts" ! -name "docs" ! -name "reports" \
    ! -name "procedures" ! -name "tasks" \
    ! -name "skills" ! -name "_tmp" ! -name "tmp_*" \
    ! -name "node_modules" ! -name "venv" ! -name ".venv*" ! -name ".git" \
    ! -name ".*" ! -name "archive" ! -name "chrome-profiles" \
    | while read -r projdir; do
      projname=$(basename "$projdir")
      md_count=$(find "$projdir" -name "*.md" \
        -not -path "*/venv/*" \
        -not -path "*/.git/*" \
        -not -path "*/node_modules/*" \
        -not -path "*/__pycache__/*" \
        -not -path "*/.venv*/*" \
        2>/dev/null | wc -l)
      if [ "$md_count" -gt 0 ]; then
        mkdir -p "$dst/${projname}"
        find "$projdir" -name "*.md" \
          -not -path "*/venv/*" \
          -not -path "*/.git/*" \
          -not -path "*/node_modules/*" \
          -not -path "*/__pycache__/*" \
          -not -path "*/.venv*/*" \
          | while read -r f; do
            relpath="${f#$projdir/}"
            target_dir="$dst/${projname}/$(dirname "$relpath")"
            mkdir -p "$target_dir"
            cp -u "$f" "$target_dir/"
          done
      fi
    done
}

# ---- Main sync ----
cd "$VAULT_DIR"

echo "[$(date '+%Y-%m-%d %H:%M:%S')] Starting Agent Vault sync..."

# 1) Sync all agent workspaces (auto-discover)
for ws_path in "$OPENCLAW_DIR"/workspace*; do
  [ -d "$ws_path" ] || continue
  ws_name=$(basename "$ws_path")
  if [ "$ws_name" = "workspace" ]; then
    agent_id="main"
  else
    agent_id="${ws_name#workspace-}"
  fi
  echo "  Syncing agent: $agent_id"
  sync_workspace "$agent_id" "$ws_path"
done

# 2) Sync shared-knowledge/
if [ -d "$OPENCLAW_DIR/shared-knowledge" ]; then
  echo "  Syncing: shared-knowledge/"
  mkdir -p "$VAULT_DIR/shared-knowledge"
  rsync -a --delete \
    --include='*/' \
    --include='*.md' \
    --exclude='.git' --exclude='.git/**' \
    --exclude='*' \
    "$OPENCLAW_DIR/shared-knowledge/" "$VAULT_DIR/shared-knowledge/"
fi

# 3) Sync skills/ (docs only)
if [ -d "$OPENCLAW_DIR/skills" ]; then
  echo "  Syncing: skills/"
  mkdir -p "$VAULT_DIR/skills"
  rsync -a --delete \
    --include='*/' \
    --include='*.md' \
    --exclude='.git' --exclude='node_modules' --exclude='__pycache__' \
    --exclude='*.pyc' --exclude='*' \
    "$OPENCLAW_DIR/skills/" "$VAULT_DIR/skills/"
  find "$VAULT_DIR/skills" -type d -empty -delete 2>/dev/null || true
fi

# 4) Sync config (for disaster recovery)
echo "  Syncing: config/"
mkdir -p "$VAULT_DIR/config"

# Main config files
for f in openclaw.json openclaw.json.bak; do
  [ -f "$OPENCLAW_DIR/$f" ] && cp -u "$OPENCLAW_DIR/$f" "$VAULT_DIR/config/"
done

# Auth profiles
[ -f "$OPENCLAW_DIR/auth-profiles.json" ] && \
  cp -u "$OPENCLAW_DIR/auth-profiles.json" "$VAULT_DIR/config/"

# Exec approvals
[ -f "$OPENCLAW_DIR/exec-approvals.json" ] && \
  cp -u "$OPENCLAW_DIR/exec-approvals.json" "$VAULT_DIR/config/"

# Directories: credentials, cookies, identity, settings, shared-config
for dir in credentials cookies identity settings shared-config; do
  if [ -d "$OPENCLAW_DIR/$dir" ]; then
    mkdir -p "$VAULT_DIR/config/$dir"
    cp -u "$OPENCLAW_DIR/$dir/"* "$VAULT_DIR/config/$dir/" 2>/dev/null || true
  fi
done

# Cron jobs
if [ -f "$OPENCLAW_DIR/cron/jobs.json" ]; then
  mkdir -p "$VAULT_DIR/config/cron"
  cp -u "$OPENCLAW_DIR/cron/jobs.json" "$VAULT_DIR/config/cron/"
fi

# Per-agent auth configs
for agent_conf in "$OPENCLAW_DIR/agents"/*/agent; do
  [ -d "$agent_conf" ] || continue
  aid=$(basename "$(dirname "$agent_conf")")
  mkdir -p "$VAULT_DIR/config/agents/$aid"
  cp -u "$agent_conf/"*.json "$VAULT_DIR/config/agents/$aid/" 2>/dev/null || true
done

# ---- Git commit & push ----
git add -A

if git diff --cached --quiet; then
  echo "[$(date '+%Y-%m-%d %H:%M:%S')] No changes to sync."
  cat > "$STATUS_FILE" <<EOF
{"status":"ok","time":"$(date -Iseconds)","files":0,"error":null}
EOF
  exit 0
fi

file_count=$(git diff --cached --name-only | wc -l)
timestamp=$(date '+%Y-%m-%d %H:%M')

git commit -m "🔄 Auto-sync ${timestamp} (${file_count} files)" \
  --author="Agent Vault <vault@openclaw.local>" \
  --quiet

if ! git push --quiet 2>&1; then
  echo "[$(date '+%Y-%m-%d %H:%M:%S')] ❌ Git push FAILED!"
  cat > "$STATUS_FILE" <<EOF
{"status":"error","time":"$(date -Iseconds)","files":${file_count},"error":"git push failed"}
EOF
  exit 1
fi

echo "[$(date '+%Y-%m-%d %H:%M:%S')] ✅ Synced and pushed ${file_count} file(s)."

cat > "$STATUS_FILE" <<EOF
{"status":"ok","time":"$(date -Iseconds)","files":${file_count},"error":null}
EOF
