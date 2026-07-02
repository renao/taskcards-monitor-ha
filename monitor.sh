#!/bin/bash
# Wrapper for cron: run one TaskCards check via docker compose.
# The .env file in this directory provides BOARD_ID, VIEW_TOKEN,
# TASKCARDS_PASSWORD and HA_WEBHOOK_URL.
set -euo pipefail

# Resolve the directory this script lives in (so cron can call it by abs path).
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
cd "$SCRIPT_DIR"

# Build the patched image once (no-op if already built / unchanged).
docker compose build --quiet

# Run a single check. State persists in ./cache; notifications go to HA.
docker compose run --rm taskcards-monitor
