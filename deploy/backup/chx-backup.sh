#!/usr/bin/env bash
# =============================================================================
# Backup diario de Chinexperience: base SQLite -> Azure Blob Storage.
#
# Lo lanza el temporizador chx-backup.timer (systemd) una vez al día. A mano:
#   sudo systemctl start chx-backup.service
#   journalctl -u chx-backup -n 30          # ver qué pasó
#
# Pasos:
#   1. backup.ts (el de la app) hace una copia CONSISTENTE con la API .backup
#      de SQLite -- nunca un `cp`, que con la app escribiendo da una copia
#      corrupta que parece buena.
#   2. Se comprueba que la copia no está rota (PRAGMA integrity_check).
#   3. Se comprime (una base SQLite baja mucho con gzip: menos que pagar).
#   4. Se sube al storage con la IDENTIDAD de la VM: pide un token a la
#      dirección interna 169.254.169.254 y Azure se lo da porque sabe quién
#      es la VM. No hay ninguna clave guardada.
#
# Costo: céntimos. En la VM quedan las 7 últimas (BACKUP_KEEP de backup.ts) y
# en Azure las de 30 días (regla de ciclo de vida de infra/terraform/storage.tf).
# =============================================================================
set -euo pipefail

APP_DIR=/opt/chinexperience
cd "$APP_DIR"

# El nombre del storage sale del .env (no es secreto: sin permiso no sirve).
ACC=$(grep -E '^BACKUP_STORAGE_ACCOUNT=' .env | cut -d= -f2- | tr -d '[:space:]"')
if [ -z "$ACC" ]; then
  echo "ERROR: falta BACKUP_STORAGE_ACCOUNT en $APP_DIR/.env" >&2
  exit 1
fi

# --- 1. Copia consistente, hecha por la propia app ---------------------------
# -T: sin terminal (systemd no tiene una). tsx directo, sin npx: menos memoria.
docker compose exec -T app node_modules/.bin/tsx backend/src/scripts/backup.ts

# La más nueva de la carpeta (el contenedor la escribió en /app/backend/data/
# backups, que es esta misma carpeta por el bind mount del compose de prod).
FILE=$(ls -1t backups/app-*.sqlite | head -1)

# --- 2. ¿Se puede abrir y está sana? -----------------------------------------
python3 - "$FILE" <<'PY'
import sqlite3, sys
con = sqlite3.connect(sys.argv[1])
res = con.execute("PRAGMA integrity_check").fetchone()[0]
cuentas = con.execute("SELECT COUNT(*) FROM users").fetchone()[0]
con.close()
if res != "ok":
    sys.exit(f"ERROR: la copia está corrupta: {res}")
print(f"Copia sana: integrity_check=ok, {cuentas} cuenta(s)")
PY

# --- 3. Comprimir -------------------------------------------------------------
gzip -kf "$FILE"
GZ="$FILE.gz"
NAME=$(basename "$GZ")

# --- 4. Subir con la identidad de la VM ---------------------------------------
TOKEN=$(curl -sf -H Metadata:true \
  "http://169.254.169.254/metadata/identity/oauth2/token?api-version=2018-02-01&resource=https://storage.azure.com/" |
  python3 -c 'import sys, json; print(json.load(sys.stdin)["access_token"])')

curl -sf -X PUT \
  -H "Authorization: Bearer $TOKEN" \
  -H "x-ms-version: 2023-11-03" \
  -H "x-ms-blob-type: BlockBlob" \
  -H "Content-Type: application/gzip" \
  --data-binary @"$GZ" \
  "https://$ACC.blob.core.windows.net/backups/$NAME"

echo "Subido a Azure: backups/$NAME ($(du -h "$GZ" | cut -f1))"
rm -f "$GZ"
