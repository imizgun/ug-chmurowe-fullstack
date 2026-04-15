#!/usr/bin/env bash
# restore.sh — przywraca dane z archiwum do named volume pg-data
# Użycie: ./restore.sh <plik_backup.tar.gz>
set -euo pipefail

ARCHIVE="${1:?Usage: ./restore.sh <backup_pg_*.tar.gz>}"
VOLUME="pg-data"
NETWORK="product-net"

[ -f "${ARCHIVE}" ] || { echo "ERROR: file '${ARCHIVE}' not found" >&2; exit 1; }

ARCHIVE_ABS="$(cd "$(dirname "${ARCHIVE}")" && pwd)/$(basename "${ARCHIVE}")"

echo "=== Restore: ${ARCHIVE} → volume '${VOLUME}' ==="

# 1. Zatrzymaj postgres żeby nie pisał w trakcie przywracania
echo "[1/4] Stopping postgres..."
docker stop postgres 2>/dev/null && docker rm postgres 2>/dev/null || true

# 2. Wyczyść volume i wgraj archiwum
echo "[2/4] Restoring data..."
docker run --rm \
  -v "${VOLUME}:/data" \
  -v "${ARCHIVE_ABS}:/archive.tar.gz:ro" \
  alpine \
  sh -c "rm -rf /data/* /data/..?* /data/.[!.]* 2>/dev/null; tar xzf /archive.tar.gz -C /data"

# 3. Uruchom postgres ponownie z tym samym volume
echo "[3/4] Starting postgres..."
docker run -d \
  --name postgres \
  --network "${NETWORK}" \
  -e POSTGRES_USER=product \
  -e POSTGRES_PASSWORD=product123 \
  -e POSTGRES_DB=products \
  -v "${VOLUME}:/var/lib/postgresql/data" \
  postgres:15-alpine

# 4. Weryfikacja — czekaj na gotowość i sprawdź dane
echo "[4/4] Verifying..."
until docker exec postgres pg_isready -q -U product 2>/dev/null; do
  printf '.'
  sleep 1
done
echo " ready."

COUNT=$(docker exec postgres \
  psql -U product -d products -t -c "SELECT COUNT(*) FROM items;" 2>/dev/null \
  | tr -d ' \n')

echo ""
echo "Restore complete. Items in database: ${COUNT}"
