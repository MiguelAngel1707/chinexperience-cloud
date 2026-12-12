#!/usr/bin/env bash
# =============================================================================
# Actualizacion automatica de Chinexperience en la VM.
#
# Lo lanza chx-update.timer cada 15 minutos. A mano:
#   sudo systemctl start chx-update.service
#   journalctl -u chx-update -n 30          # ver que paso
#
# Que hace:
#   1. Si el .env apunta a la etiqueta "prod", pregunta a Docker Hub si hay una
#      imagen nueva con esa etiqueta (la sube GitHub Actions al publicar).
#   2. Si la hay, reinicia la app con ella y espera a que el healthcheck diga
#      que esta viva.
#   3. Borra la imagen vieja que quedo sin etiqueta, para no llenar el disco.
#
# Para VOLVER ATRAS a una version: en el .env, APP_IMAGE=...:v3 y
# `docker compose up -d`. Con una version fija, este script no toca nada
# hasta que vuelvas a poner :prod.
# =============================================================================
set -euo pipefail

APP_DIR=/opt/chinexperience
cd "$APP_DIR"

IMG=$(grep -E '^APP_IMAGE=' .env | cut -d= -f2- | tr -d '[:space:]"')
case "$IMG" in
  *:prod) ;;
  *)
    echo "APP_IMAGE=$IMG es una version fija: no se actualiza sola."
    exit 0
    ;;
esac

antes=$(docker image inspect --format '{{.Id}}' "$IMG" 2>/dev/null || echo "ninguna")
# `docker pull` y NO `docker compose pull`: el compose de produccion tiene
# `pull_policy: missing` (no bajar si ya hay una copia local), y compose pull
# la respeta -- con :prod ya presente, "Skipped" para siempre y la VM nunca
# veia la version nueva. docker pull siempre pregunta a Docker Hub.
docker pull --quiet "$IMG" >/dev/null
despues=$(docker image inspect --format '{{.Id}}' "$IMG")

if [ "$antes" = "$despues" ]; then
  echo "Sin cambios ($IMG)."
  exit 0
fi

echo "Imagen nueva en $IMG: reiniciando la app."
docker compose up -d

# Hasta 3 minutos para que el healthcheck de docker-compose.yml diga "healthy".
contenedor=$(docker compose ps -q app)
for _ in $(seq 1 36); do
  estado=$(docker inspect --format '{{.State.Health.Status}}' "$contenedor" 2>/dev/null || echo "?")
  if [ "$estado" = "healthy" ]; then
    echo "App arriba y sana con la imagen nueva."
    # Solo las imagenes SIN etiqueta (la vieja :prod que acaba de quedar
    # huerfana). Las versiones con etiqueta (v3, v4...) se quedan para poder
    # volver atras.
    docker image prune -f >/dev/null
    exit 0
  fi
  sleep 5
done

echo "ERROR: la app no quedo sana en 3 minutos (estado: $estado)." >&2
echo "Mira: docker compose logs --tail 50 app" >&2
exit 1
