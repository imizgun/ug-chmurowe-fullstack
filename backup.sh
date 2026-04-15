#!/usr/bin/env bash
# Użycie: ./backup.sh [katalog_docelowy]
set -euo pipefail

VOLUME="pg-data"
DEST="${1:-.}"
TIMESTAMP="$(date +%Y%m%d_%H%M%S)"
ARCHIVE="backup_${VOLUME}_${TIMESTAMP}.tar.gz"

# Sprawdź czy volume istnieje
docker volume inspect "${VOLUME}" > /dev/null 2>&1 || {
  echo "ERROR: volume '${VOLUME}' does not exist" >&2
  exit 1
}

echo "Backing up volume '${VOLUME}' → ${DEST}/${ARCHIVE} ..."

docker run --rm \
  -v "${VOLUME}:/data:ro" \
  -v "${DEST}:/backup" \
  alpine \
  tar czf "/backup/${ARCHIVE}" -C /data .

echo "Done: ${DEST}/${ARCHIVE}  ($(du -sh "${DEST}/${ARCHIVE}" | cut -f1))"
