#!/usr/bin/env bash
# start.sh — uruchamia całe środowisko Product Dashboard v5
# Wyłącznie docker run + docker network + docker volume (bez Docker Compose)
set -euo pipefail

REGISTRY="localhost:5000"
BACKEND_IMAGE="${REGISTRY}/product-backend:v5"
FRONTEND_IMAGE="${REGISTRY}/product-frontend:v5"
NETWORK="product-net"
PG_VOLUME="pg-data"
BACKEND_LOGS="backend-logs"
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

# ── Named volumes ─────────────────────────────────────────────────────────────
docker volume create "${PG_VOLUME}"    2>/dev/null || true
docker volume create "${BACKEND_LOGS}" 2>/dev/null || true

# ── Network ───────────────────────────────────────────────────────────────────
docker network create "${NETWORK}" 2>/dev/null || true

# ── PostgreSQL — named volume: dane przeżywają restart kontenera ──────────────
docker run -d \
  --name postgres \
  --network "${NETWORK}" \
  -e POSTGRES_USER=product \
  -e POSTGRES_PASSWORD=product123 \
  -e POSTGRES_DB=products \
  -v "${PG_VOLUME}:/var/lib/postgresql/data" \
  postgres:15-alpine

# ── Redis — tmpfs: efemeryczny cache, zero zapisu na dysk ────────────────────
docker run -d \
  --name redis \
  --network "${NETWORK}" \
  --tmpfs /data:size=64m \
  redis:7-alpine redis-server --save ""

# ── Backend — named volume na logi, tmpfs na /tmp ─────────────────────────────
docker run -d \
  --name product-backend \
  --network "${NETWORK}" \
  -e DATABASE_URL="postgresql://product:product123@postgres:5432/products" \
  -e REDIS_URL="redis://redis:6379" \
  -e PORT=3000 \
  -v "${BACKEND_LOGS}:/app/logs" \
  --tmpfs /tmp:size=64m \
  "${BACKEND_IMAGE}"

# ── Frontend — bind mount nginx.conf, tmpfs na /tmp ───────────────────────────
docker run -d \
  --name product-frontend \
  --network "${NETWORK}" \
  -p 80:8080 \
  -v "${SCRIPT_DIR}/frontend/nginx.conf:/etc/nginx/nginx.conf:ro" \
  --tmpfs /tmp:size=64m \
  "${FRONTEND_IMAGE}"
