#!/bin/bash
# Builds a debug app, quits the running copy and opens the new one.
set -euo pipefail
cd "$(dirname "$0")/.."
scripts/build-app.sh debug
pkill -x Clip 2>/dev/null || true
sleep 0.5
open build/Clip.app
