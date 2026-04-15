#!/usr/bin/env bash
# run_dev.sh — uruchamia backend w trybie deweloperskim
set -euo pipefail

NETWORK="product-net"
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
DEV_CONTAINER="product-backend-dev"

# Zatrzymaj poprzedni dev-kontener jeśli istnieje
docker stop "${DEV_CONTAINER}" 2>/dev/null && docker rm "${DEV_CONTAINER}" 2>/dev/null || true

# Zatrzymaj kontener produkcyjny żeby zwolnić nazwę w sieci
docker stop product-backend 2>/dev/null && docker rm product-backend 2>/dev/null || true

echo "Starting backend in DEV mode (bind mount + nodemon)..."
echo "  Source: ${SCRIPT_DIR}/backend  →  /app  (live, no rebuild needed)"

docker run -d \
  --name "${DEV_CONTAINER}" \
  --network "${NETWORK}" \
  -e DATABASE_URL="postgresql://product:product123@postgres:5432/products" \
  -e REDIS_URL="redis://redis:6379" \
  -e PORT=3000 \
  -e NODE_ENV=development \
  -v "${SCRIPT_DIR}/backend:/app" \
  -w /app \
  --tmpfs /tmp:size=64m \
  node:18-alpine \
  sh -c "npm install --silent && npx nodemon --legacy-watch index.js"

echo ""
echo "Dev container '${DEV_CONTAINER}' started."
echo "Edit ./backend/index.js on host — nodemon will reload automatically."
echo ""
echo "Logs:  docker logs -f ${DEV_CONTAINER}"
echo "Stop:  docker stop ${DEV_CONTAINER} && docker rm ${DEV_CONTAINER}"
