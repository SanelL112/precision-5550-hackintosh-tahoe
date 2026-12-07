#!/usr/bin/env bash
set -euo pipefail

# Fallback pmset profile using classic S4 hibernation (hibernatemode 25).
# Use this if you disable S0ixStandby.kext / DeepIdleInputWake.kext and want
# safe power-off sleep instead of S3/S0ix.

sudo pmset -a \
  hibernatemode 25 \
  standby 1 \
  standbydelaylow 1 \
  standbydelayhigh 1 \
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

echo "Applied S4 hibernate fallback pmset profile:"
pmset -g custom
