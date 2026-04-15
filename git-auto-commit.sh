#!/bin/bash
# 自动提交 tender-ai 项目的改动
# 使用方法: ./git-auto-commit.sh [commit_message]

REPO_DIR="/root/.openclaw/workspace/tender-ai"
cd "$REPO_DIR"

GIT_EMAIL="shrimpmaster@ai.local"
GIT_NAME="虾老大"

git config user.email "$GIT_EMAIL"
git config user.name "$GIT_NAME"

# 检查是否有未提交的改动
if git diff --quiet && git diff --cached --quiet; then
    echo "[$(date)] tender-ai: 无变动，跳过"
    exit 0
fi

# 获取commit message，默认带时间戳
MSG="${1:-"chore: 自动提交更新 ($(date '+%Y-%m-%d %H:%M'))"}"

git add -A
git commit -m "$MSG"

# 推送到远程
git push origin master

echo "[$(date)] tender-ai: 已提交并推送"
