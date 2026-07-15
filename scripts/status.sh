#!/bin/bash
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
NGINX_CONF="$SCRIPT_DIR/../nginx/nginx.conf"

echo "=================================================="
echo "  Blue-Green Deployment Status"
echo "=================================================="

if grep -q "blue_app" "$NGINX_CONF"; then
    ACTIVE_ENV="BLUE"
    ACTIVE_PORT="5001"
    STANDBY_ENV="GREEN"
    STANDBY_PORT="5002"
elif grep -q "green_app" "$NGINX_CONF"; then
    ACTIVE_ENV="GREEN"
    ACTIVE_PORT="5002"
    STANDBY_ENV="BLUE"
    STANDBY_PORT="5001"
else
    echo "Warning: Nginx is not pointing to any known backend in nginx.conf"
    exit 1
fi


echo " Active Traffic Route: $ACTIVE_ENV (Port: $ACTIVE_PORT)"
echo " Standby Environment : $STANDBY_ENV (Port: $STANDBY_PORT)"
echo "--------------------------------------------------"

echo " Container Runtime Status:"
for container in "blue_app" "green_app" "nginx_proxy"; do
    if docker ps --format '{{.Names}}' | grep -q "^${container}$"; then
        STATUS="RUNNING"
    else
        STATUS="STOPPED"
    fi
    echo "  - $container: $STATUS"
done
echo "=================================================="