#!/usr/bin/env bash
set -euo pipefail

VOLUMES=("pg-data" "backend-logs")

for vol in "${VOLUMES[@]}"; do
  echo "┌─────────────────────────────────────────"
  echo "│ Volume: ${vol}"

  # Sprawdź czy volume istnieje
  if ! docker volume inspect "${vol}" > /dev/null 2>&1; then
    echo "│  (not found)"
    echo "└─────────────────────────────────────────"
    echo ""
    continue
  fi

  # Lokalizacja na hoście
  MOUNTPOINT="$(docker volume inspect "${vol}" --format '{{.Mountpoint}}')"
  echo "│  Host path : ${MOUNTPOINT}"

  # Rozmiar — uruchom kontener alpine żeby obejść uprawnienia root
  SIZE="$(docker run --rm -v "${vol}:/data:ro" alpine du -sh /data 2>/dev/null | cut -f1)"
  echo "│  Size      : ${SIZE}"

  # Kontenery aktualnie używające volume
  CONTAINERS="$(docker ps -a --filter "volume=${vol}" --format '{{.Names}} ({{.Status}})')"
  if [ -z "${CONTAINERS}" ]; then
    echo "│  Containers: (none)"
  else
    while IFS= read -r line; do
      echo "│  Container : ${line}"
    done <<< "${CONTAINERS}"
  fi

  echo "└─────────────────────────────────────────"
  echo ""
done
