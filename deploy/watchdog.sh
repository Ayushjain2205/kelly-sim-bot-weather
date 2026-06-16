#!/usr/bin/env bash
# Restart bot if dashboard export is stale or container is unhealthy.
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT"

MAX_AGE_MIN=25
LOG="$ROOT/data/watchdog.log"
mkdir -p "$ROOT/data"

log() {
  echo "$(date -u +"%Y-%m-%dT%H:%M:%SZ") $*"
}

if ! command -v docker >/dev/null 2>&1; then
  log "ERROR docker not found"
  exit 1
fi

if [[ "$(docker inspect -f '{{.State.Running}}' weatherbot 2>/dev/null)" != "true" ]]; then
  log "WARN bot container not running — starting stack"
  docker compose up -d bot
  exit 0
fi

HEALTH="$(docker inspect --format='{{.State.Health.Status}}' weatherbot 2>/dev/null || echo "unknown")"
if [[ "$HEALTH" == "unhealthy" ]]; then
  log "RESTART bot health=$HEALTH"
  docker compose restart bot
  log "RESTART done (unhealthy)"
  exit 0
fi

if python3 "$ROOT/deploy/healthcheck.py" "$MAX_AGE_MIN"; then
  exit 0
fi

log "RESTART bot dashboard stale (>${MAX_AGE_MIN}m)"
docker compose restart bot
log "RESTART done (stale)"
