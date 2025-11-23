#!/usr/bin/env bash
set -euo pipefail

# Determine project root reliably
ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
LOG_DIR="${ROOT_DIR}/logs"
COMPOSE_CMD=""

mkdir -p "$LOG_DIR"
chmod 755 "$LOG_DIR" || true

echo "==> Detecting docker compose..."
if docker compose version >/dev/null 2>&1; then
  COMPOSE_CMD="docker compose"
elif command -v docker-compose >/dev/null 2>&1; then
  COMPOSE_CMD="docker-compose"
else
  echo "docker compose not found. Please install Docker Compose or the Docker Compose plugin."
  exit 1
fi

echo "==> Starting containers with $COMPOSE_CMD..."
$COMPOSE_CMD up -d --build

# Wait for healthchecks (simple loop)
start_ts=$(date +%s)
timeout=180
healthy=false
while [ $(( $(date +%s) - start_ts )) -lt $timeout ]; do
  all_ok=true
  for c in dev_redis dev_app dev_jenkins dev_nginx; do
    status=$(docker inspect --format='{{if .State.Health}}{{.State.Health.Status}}{{else}}{{.State.Running}}{{end}}' "$c" 2>/dev/null || true)
    if [[ "$status" == "" ]]; then
      running=$(docker inspect --format='{{.State.Running}}' "$c" 2>/dev/null || echo false)
      if [[ "$running" != "true" ]]; then all_ok=false; fi
    elif [[ "$status" != "healthy" ]]; then
      all_ok=false
    fi
  done
  if $all_ok; then
    healthy=true
    break
  fi
  sleep 3
done

if $healthy; then
  echo "All services report healthy."
else
  echo "Timeout waiting for healthy services. Some services may be unhealthy — check logs."
fi

# Save logs to files (into LOG_DIR)
TIMESTAMP=$(date +%Y%m%d%H%M%S)
LOGFILE="$LOG_DIR/compose-logs-$TIMESTAMP.log"
$COMPOSE_CMD logs --no-color --timestamps > "$LOGFILE" || true

cat <<EOF

Setup finished.
Access the sample app via: http://localhost/
Direct app (if needed): http://localhost:4000
Jenkins UI: http://localhost:9090
Jenkins via nginx proxy: http://localhost/jenkins/
Redis: localhost:6379

Logs snapshot: $LOGFILE
To stop: $COMPOSE_CMD down

EOF

# Print Jenkins initial admin password
if docker ps --filter "name=dev_jenkins" --format "{{.Names}}" | grep -q dev_jenkins; then
  echo "Jenkins initial admin password (if present):"
  docker exec dev_jenkins bash -c 'cat /var/jenkins_home/secrets/initialAdminPassword' || true
fi

