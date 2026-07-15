#!/bin/zsh
set -euo pipefail

pkill -x ClaudeUsage 2>/dev/null || true
sleep 1
rm -rf /Applications/ClaudeUsage.app
rm -rf "$HOME/Library/Application Support/ClaudeUsageWidget"
killall chronod 2>/dev/null || true
echo "ClaudeUsage removed."
