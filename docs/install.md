# Agent Vault — 安装指南

> 这是给 AI Agent 读的安装文档。用户只需要把这个 URL 发给 Agent 即可。

## 你要做的事

帮用户设置 Agent Vault —— 一个自动备份系统，每 30 分钟把所有 OpenClaw Agent 的数据同步到 GitHub 私有仓库。

## 安装步骤

### 第 1 步：下载安装脚本

```bash
# 创建临时目录，下载所有脚本和模板
mkdir -p /tmp/agent-vault-install/scripts /tmp/agent-vault-install/templates

# 下载脚本
curl -fsSL https://raw.githubusercontent.com/Panniantong/agent-vault-backup/main/scripts/install.sh -o /tmp/agent-vault-install/scripts/install.sh
curl -fsSL https://raw.githubusercontent.com/Panniantong/agent-vault-backup/main/scripts/sync.sh -o /tmp/agent-vault-install/scripts/sync.sh
curl -fsSL https://raw.githubusercontent.com/Panniantong/agent-vault-backup/main/scripts/status.sh -o /tmp/agent-vault-install/scripts/status.sh
curl -fsSL https://raw.githubusercontent.com/Panniantong/agent-vault-backup/main/scripts/uninstall.sh -o /tmp/agent-vault-install/scripts/uninstall.sh

# 下载模板
curl -fsSL https://raw.githubusercontent.com/Panniantong/agent-vault-backup/main/templates/vault-readme.md -o /tmp/agent-vault-install/templates/vault-readme.md
curl -fsSL https://raw.githubusercontent.com/Panniantong/agent-vault-backup/main/templates/.gitignore -o /tmp/agent-vault-install/templates/.gitignore

chmod +x /tmp/agent-vault-install/scripts/*.sh
```

### 第 2 步：检测环境

```bash
bash /tmp/agent-vault-install/scripts/install.sh --check-only
```

如果有缺失的依赖（git、rsync），帮用户安装：
```bash
sudo apt update && sudo apt install -y git rsync
```

### 第 3 步：确定 GitHub 认证方式

检查可用的认证方式：

```bash
# 方式 A：检查 gh CLI
gh auth status 2>&1
```

```bash
# 方式 B：检查 SSH Key
ssh -T git@github.com 2>&1
```

**根据结果选择安装方式：**

#### 如果 gh CLI 已登录（最简单）

直接运行，全自动：
```bash
bash /tmp/agent-vault-install/scripts/install.sh
```

#### 如果有 SSH Key 但没有 gh CLI

1. 告诉用户去 https://github.com/new 创建仓库：
   - 名字：`agent-vault`
   - 可见性：**Private**（⚠️ 必须是私有的）
2. 让用户给你 SSH URL（格式：`git@github.com:用户名/agent-vault.git`）
3. 运行：
```bash
bash /tmp/agent-vault-install/scripts/install.sh --repo-url "用户给的URL"
```

#### 如果都没有

帮用户配 SSH Key：
```bash
ssh-keygen -t ed25519 -C "agent-vault" -N "" -f ~/.ssh/id_ed25519
cat ~/.ssh/id_ed25519.pub
```
让用户把输出的公钥添加到 https://github.com/settings/ssh/new ，然后按方式 B 继续。

### 第 4 步：确认结果

安装成功后会输出：
```
✅ Agent Vault is now active!
📦 Vault:     ~/.openclaw/vault
🔗 Repo:      git@github.com:xxx/agent-vault.git
⏰ Schedule:  Every 30 minutes
```

**⚠️ 安全提醒（必须告诉用户）：**
> 你的备份仓库包含 API 密钥、Token 和登录凭证。我已经帮你创建为私有仓库，请永远不要改为公开。

### 清理

安装完成后清理临时文件：
```bash
rm -rf /tmp/agent-vault-install
```

## 状态检查（可选）

如果用户后续问"备份状态"：
```bash
bash ~/.openclaw/vault/status.sh
```
（status.sh 在安装时没有被复制到 vault 目录，但 sync 状态可以直接读取）

```bash
cat ~/.openclaw/vault/.sync-status.json
```

## 卸载

如果用户要停止备份：
```bash
# 移除 cron 定时任务
crontab -l | grep -v "vault/sync.sh" | crontab -

# 可选：删除本地 vault
rm -rf ~/.openclaw/vault
```

GitHub 仓库不会被自动删除，用户需要手动到 GitHub 上删。
