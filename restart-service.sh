#!/usr/bin/env bash
#
# restart-service.sh
# Restarts the ministry-web Docker container and verifies the HTTP endpoint.

set -euo pipefail

CONTAINER="ministry-web"
HEALTH_URL="http://127.0.0.1:8080/"
MAX_ATTEMPTS=5
SLEEP_SECONDS=2

log() {
  printf '%s %s\n' "$(date -Is)" "$*"
}

# 1. Confirm the container exists before changing anything.
if ! docker inspect "$CONTAINER" >/dev/null 2>&1; then
  log "ERROR: container $CONTAINER was not found. Aborting."
  exit 1
fi

# 2. Capture current state and logs.
log "Pre-restart container status:"
docker ps -a --filter "name=$CONTAINER"
docker logs --tail 30 "$CONTAINER" || true

before_code=$(curl -sS -o /dev/null -w "%{http_code}" "$HEALTH_URL" || true)
log "Pre-restart HTTP status: $before_code"

# 3. Restart the existing container.
log "Restarting $CONTAINER"
docker restart "$CONTAINER" >/dev/null

# 4. Verify container state and real HTTP health.
running=$(docker inspect -f '{{.State.Running}}' "$CONTAINER")
if [ "$running" != "true" ]; then
  log "FAIL: $CONTAINER is not running after restart."
  exit 2
fi

for attempt in $(seq 1 "$MAX_ATTEMPTS"); do
  code=$(curl -sS -o /dev/null -w "%{http_code}" "$HEALTH_URL" || true)
  log "Health-check attempt $attempt/$MAX_ATTEMPTS: HTTP $code"

  if [ "$code" = "200" ]; then
    log "OK: $CONTAINER is healthy at $HEALTH_URL"
    exit 0
  fi

  sleep "$SLEEP_SECONDS"
done

log "FAIL: $CONTAINER restarted but did not return HTTP 200."
docker logs --tail 50 "$CONTAINER" || true
exit 3
