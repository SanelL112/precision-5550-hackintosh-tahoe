#!/usr/bin/env bash
set -euo pipefail

# Configure macOS pmset for S0ixStandby (S0 Deep Idle / Modern Standby)
# Requires SSDT-DEEPIDLE.aml, S0ixStandby.kext, and DeepIdleInputWake.kext loaded.

sudo pmset -a \
  hibernatemode 0 \
  standby 0 \
  autopoweroff 0 \
  powernap 0 \
  tcpkeepalive 0 \
  proximitywake 0 \
  ttyskeepawake 1

sudo pmset -c \
  womp 0 \
  sleep 0 \
  displaysleep 10

sudo pmset -b \
  sleep 15 \
  displaysleep 5

echo "Applied S0ixStandby pmset profile:"
pmset -g custom
