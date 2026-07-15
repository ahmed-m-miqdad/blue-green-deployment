#!/bin/bash

NGINX_CONF="../nginx/nginx.conf"
DOCKER_COMPOSE_FILE="../docker-compose.yml"
LOG_FILE="../logs/deploy.log"

log() {
    local message="$1"
    echo "$(date '+%Y-%m-%d %H:%M:%S') [ROLLBACK] $message" | tee -a "$LOG_FILE"
}

log "Rollback initiated!"
mkdir -p "$(dirname "$LOG_FILE")"

if grep -q "green_app:5000" "$NGINX_CONF"; then
    FAILED="green"
    FAILED_SERVICE="green_app"
    RESTORE="blue"
    sed 's/green_app:5000/blue_app:5000/g' "$NGINX_CONF" > "$NGINX_CONF.tmp"
else
    FAILED="blue"
    FAILED_SERVICE="blue_app"
    RESTORE="green"
    sed 's/blue_app:5000/green_app:5000/g' "$NGINX_CONF" > "$NGINX_CONF.tmp"
fi

log "Rolling back: $FAILED failed -> restoring $RESTORE"

cat "$NGINX_CONF.tmp" > "$NGINX_CONF"
rm "$NGINX_CONF.tmp"

docker exec nginx_proxy nginx -s reload
log "Traffic restored to $RESTORE."

docker compose -f "$DOCKER_COMPOSE_FILE" stop "$FAILED_SERVICE"
log "Rollback complete."