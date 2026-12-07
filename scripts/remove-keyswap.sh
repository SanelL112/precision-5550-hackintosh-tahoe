#!/usr/bin/env bash
set -euo pipefail

# Remove the Option <-> Command hidutil LaunchAgent and restore default macOS modifier mapping.

PLIST_PATH="$HOME/Library/LaunchAgents/com.local.keyswap.plist"

launchctl bootout "gui/$(id -u)/com.local.keyswap" 2>/dev/null || true
rm -f "$PLIST_PATH"
/usr/bin/hidutil property --set '{"UserKeyMapping":[]}'

echo "Removed keyswap LaunchAgent and cleared UserKeyMapping:"
/usr/bin/hidutil property --get UserKeyMapping
