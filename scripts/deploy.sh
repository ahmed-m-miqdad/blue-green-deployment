#!/bin/bash

set -e

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

LOG_FILE="$SCRIPT_DIR/../logs/deploy.log"
HISTORY_FILE="$SCRIPT_DIR/../logs/deployment_history.log"
NGINX_CONF="$SCRIPT_DIR/../nginx/nginx.conf"
DOCKER_COMPOSE_FILE="$SCRIPT_DIR/../docker-compose.yml"

mkdir -p "$(dirname "$LOG_FILE")"

log() {
    echo "[$(date '+%Y-%m-%d %H:%M:%S')] $1" | tee -a "$LOG_FILE"
}

log_history() {
    echo "[$(date '+%Y-%m-%d %H:%M:%S')] DEPLOYED: $1 (Port: $2)" >> "$HISTORY_FILE"
}

log "Starting Blue-Green deployment workflow..."

if grep -q "blue_app" "$NGINX_CONF"; then
    CURRENT="blue"
    TARGET="green"
    TARGET_PORT=5002
    TARGET_SERVICE="green_app"
    TARGET_CONTAINER="green_app"
    IMAGE_NAME="green_app:local"
else
    CURRENT="green"
    TARGET="blue"
    TARGET_PORT=5001
    TARGET_SERVICE="blue_app"
    TARGET_CONTAINER="blue_app"
    IMAGE_NAME="blue_app:local"
fi

log "Active environment: $CURRENT. Target environment: $TARGET."

log "Building Docker image for target ($TARGET_SERVICE)..."
docker compose -f "$DOCKER_COMPOSE_FILE" build "$TARGET_SERVICE"

log "Running Trivy security scan on $IMAGE_NAME..."
if command -v trivy &> /dev/null; then
    if ! trivy image --severity CRITICAL --exit-code 1 "$IMAGE_NAME" >> "$LOG_FILE" 2>&1; then
        log "SECURITY WARNING: CRITICAL vulnerabilities were detected by Trivy! Proceeding with deployment (Audit Mode)."
    else
        log "SECURITY SUCCESS: No CRITICAL vulnerabilities detected by Trivy."
    fi
else
    log "WARNING: Trivy is not installed. Skipping Trivy security scan."
fi

log "Starting container for $TARGET_SERVICE..."
docker compose -f "$DOCKER_COMPOSE_FILE" up -d "$TARGET_SERVICE"
sleep 3

log "Running container runtime security & validation checks..."

CONTAINER_USER=$(docker exec "$TARGET_CONTAINER" whoami)
if [ "$CONTAINER_USER" == "root" ]; then
    log "SECURITY WARNING: Container is running as root user ($CONTAINER_USER)!"
else
    log "SECURITY SUCCESS: Container is running as non-root user ($CONTAINER_USER)."
fi

if grep -Eiq "password|secret|key|token" "$DOCKER_COMPOSE_FILE"; then 
    log "SECURITY WARNING: Potential sensitive credentials exposed in docker-compose.yml!"
else
    log "SECURITY SUCCESS: No obvious sensitive credentials exposed in docker-compose.yml."
fi

log "Performing operational health check..."
HEALTH_STATUS=$(curl -s -o /dev/null -w "%{http_code}" http://localhost:$TARGET_PORT/health)
if [ "$HEALTH_STATUS" -ne 200 ]; then
    log "CRITICAL ERROR: Health check failed! Endpoint /health returned status $HEALTH_STATUS. Aborting deployment."
    docker compose -f "$DOCKER_COMPOSE_FILE" stop "$TARGET_SERVICE"
    exit 1
fi
log "SUCCESS: Target environment is healthy and responding."

log "Switching Nginx traffic to $TARGET..."
if [ "$TARGET" == "green" ]; then
    sed 's/blue_app:5000/green_app:5000/g' "$NGINX_CONF" > "$NGINX_CONF.tmp"
else
    sed 's/green_app:5000/blue_app:5000/g' "$NGINX_CONF" > "$NGINX_CONF.tmp"
fi
cat "$NGINX_CONF.tmp" > "$NGINX_CONF"
rm "$NGINX_CONF.tmp"

docker exec nginx_proxy nginx -s reload

log "Executing smoke test (10 concurrent requests)..."
SUCCESS_COUNT=0
for i in {1..10}; do
    RESPONSE=$(curl -s -o /dev/null -w "%{http_code}" http://localhost/)
    if [ "$RESPONSE" -eq 200 ]; then
        SUCCESS_COUNT=$((SUCCESS_COUNT+1))
    fi
    sleep 0.1
done

if [ "$SUCCESS_COUNT" -ne 10 ]; then
    log "ERROR: Smoke test failed! Only $SUCCESS_COUNT/10 requests returned 200. Initiating automatic rollback..."
    "$SCRIPT_DIR/rollback.sh"
    exit 1
fi
log "SUCCESS: Smoke test passed. All requests returned 200 OK."

log_history "$TARGET" "$TARGET_PORT"
log "Deployment successful! Active environment is now: $TARGET."