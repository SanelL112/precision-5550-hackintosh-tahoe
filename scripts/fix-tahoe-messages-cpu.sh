#!/usr/bin/env bash
set -euo pipefail

# Workaround for macOS 26 Tahoe Messages UI / image-send freeze caused by
# suggestd / textunderstandingd indexing MobileSMS at >100% CPU.

defaults write com.apple.suggestions AppCanShowSiriSuggestionsBlacklist -array-add "com.apple.MobileSMS"
defaults write com.apple.suggestions SiriCanLearnFromAppBlacklist -array-add "com.apple.MobileSMS"

killall suggestd textunderstandingd 2>/dev/null || true

echo "Added com.apple.MobileSMS to Siri suggestions blacklists and restarted suggestd/textunderstandingd."
