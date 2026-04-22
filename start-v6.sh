#!/usr/bin/env bash
# start-v6.sh — uruchamia całe środowisko Product Dashboard v6
# Wyłącznie docker run + docker network (bez Docker Compose)
set -euo pipefail

REGISTRY="localhost:5000"
BACKEND_IMAGE="${REGISTRY}/product-backend:v6"
NGINX_IMAGE="${REGISTRY}/nginx-proxy:v6"
WORKER_IMAGE="${REGISTRY}/product-worker:v6"

PROXY_NET="proxy-net"
APP_NET="app-net"
DB_NET="db-net"

# Static IPs
NGINX_IP="172.30.0.2"
B1_PROXY_IP="172.30.0.10"
B2_PROXY_IP="172.30.0.11"
WORKER_APP_IP="172.31.0.10"
REDIS_IP="172.31.0.20"
POSTGRES_IP="172.32.0.20"
B1_DB_IP="172.32.0.10"
B2_DB_IP="172.32.0.11"
WORKER_DB_IP="172.32.0.30"

# MAC addresses
NGINX_MAC="02:42:ac:1e:00:02"
B1_MAC="02:42:ac:1e:00:0a"
B2_MAC="02:42:ac:1e:00:0b"
WORKER_MAC="02:42:ac:1f:00:0a"
REDIS_MAC="02:42:ac:1f:00:14"
POSTGRES_MAC="02:42:ac:20:00:14"

# ── Cleanup ───────────────────────────────────────────────────────────────────
docker stop nginx-proxy backend_1 backend_2 worker redis postgres 2>/dev/null || true
docker rm   nginx-proxy backend_1 backend_2 worker redis postgres 2>/dev/null || true
docker network rm "${PROXY_NET}" "${APP_NET}" "${DB_NET}" 2>/dev/null || true

# ── Networks ──────────────────────────────────────────────────────────────────
docker network create --driver bridge --subnet 172.30.0.0/24 --gateway 172.30.0.1 "${PROXY_NET}"
docker network create --driver bridge --subnet 172.31.0.0/24 --gateway 172.31.0.1 "${APP_NET}"
docker network create --driver bridge --subnet 172.32.0.0/24 --gateway 172.32.0.1 "${DB_NET}"

# ── PostgreSQL — wyłącznie w db-net ──────────────────────────────────────────
docker run -d \
  --name postgres \
  --network "${DB_NET}" --ip "${POSTGRES_IP}" --mac-address "${POSTGRES_MAC}" \
  -e POSTGRES_USER=worker \
  -e POSTGRES_PASSWORD=worker123 \
  -e POSTGRES_DB=tasks \
  postgres:15-alpine

# ── Redis — wyłącznie w app-net ───────────────────────────────────────────────
docker run -d \
  --name redis \
  --network "${APP_NET}" --ip "${REDIS_IP}" --mac-address "${REDIS_MAC}" \
  redis:7-alpine

# ── Backend 1 — proxy-net + db-net ───────────────────────────────────────────
docker run -d \
  --name backend_1 \
  --network "${PROXY_NET}" --ip "${B1_PROXY_IP}" --mac-address "${B1_MAC}" \
  -e PORT=3000 -e INSTANCE_ID=backend_1 \
  "${BACKEND_IMAGE}"
docker network connect --ip "${B1_DB_IP}" "${DB_NET}" backend_1

# ── Backend 2 — proxy-net + db-net ───────────────────────────────────────────
docker run -d \
  --name backend_2 \
  --network "${PROXY_NET}" --ip "${B2_PROXY_IP}" --mac-address "${B2_MAC}" \
  -e PORT=3001 -e INSTANCE_ID=backend_2 \
  "${BACKEND_IMAGE}"
docker network connect --ip "${B2_DB_IP}" "${DB_NET}" backend_2

# ── Worker — app-net + db-net (brak portu na hoście) ─────────────────────────
docker run -d \
  --name worker \
  --network "${APP_NET}" --ip "${WORKER_APP_IP}" --mac-address "${WORKER_MAC}" \
  -e REDIS_URL="redis://redis:6379" \
  -e DATABASE_URL="postgresql://worker:worker123@postgres:5432/tasks" \
  "${WORKER_IMAGE}"
docker network connect --ip "${WORKER_DB_IP}" "${DB_NET}" worker

# ── Nginx proxy — proxy-net, port 80 na hoście ───────────────────────────────
docker run -d \
  --name nginx-proxy \
  --network "${PROXY_NET}" --ip "${NGINX_IP}" --mac-address "${NGINX_MAC}" \
  -p 80:80 \
  "${NGINX_IMAGE}"

echo ""
echo "=== Środowisko v6 uruchomione ==="
echo "  nginx-proxy : http://localhost:80"
echo "  backend_1   : proxy-net + db-net"
echo "  backend_2   : proxy-net + db-net"
echo "  worker      : app-net + db-net (brak portu na hoście)"
echo "  redis       : app-net"
echo "  postgres    : db-net"
