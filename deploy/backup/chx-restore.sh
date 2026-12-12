#!/usr/bin/env bash
# =============================================================================
# Restaurar la base desde un backup de Azure.
#
#   ./chx-restore.sh                                  # lista los backups
#   ./chx-restore.sh app-2026-12-11T08-03-12-000Z.sqlite.gz   # restaura ese
#
# Lo que hace al restaurar:
#   1. Descarga el backup (con la identidad de la VM) y comprueba que está sano.
#   2. Pide confirmación.
#   3. Para la app, aparta la base actual (NO la borra: queda como
#      app.sqlite.antes-<fecha>), pone el backup en su sitio y arranca la app.
#
# Un backup que nunca se ha restaurado no es un backup: es una esperanza.
# Pruébalo al menos una vez.
# =============================================================================
set -euo pipefail

APP_DIR=/opt/chinexperience
DB_DIR="$APP_DIR/backend/data/db"
cd "$APP_DIR"

ACC=$(grep -E '^BACKUP_STORAGE_ACCOUNT=' .env | cut -d= -f2- | tr -d '[:space:]"')
[ -n "$ACC" ] || { echo "ERROR: falta BACKUP_STORAGE_ACCOUNT en .env" >&2; exit 1; }

TOKEN=$(curl -sf -H Metadata:true \
  "http://169.254.169.254/metadata/identity/oauth2/token?api-version=2018-02-01&resource=https://storage.azure.com/" |
  python3 -c 'import sys, json; print(json.load(sys.stdin)["access_token"])')
URL="https://$ACC.blob.core.windows.net/backups"
H=(-H "Authorization: Bearer $TOKEN" -H "x-ms-version: 2023-11-03")

# --- Sin argumento: listar lo que hay ----------------------------------------
if [ $# -eq 0 ]; then
  echo "Backups en Azure (el más nuevo al final):"
  curl -sf "${H[@]}" "$URL?restype=container&comp=list" |
    python3 -c 'import sys, re; [print("  " + n) for n in sorted(re.findall(r"<Name>([^<]+)</Name>", sys.stdin.read()))]'
  echo
  echo "Para restaurar uno:  $0 <nombre>"
  exit 0
fi

NAME="$1"
TMP=$(mktemp -d)
trap 'rm -rf "$TMP"' EXIT

# --- 1. Descargar y comprobar ------------------------------------------------
curl -sf "${H[@]}" -o "$TMP/backup.sqlite.gz" "$URL/$NAME"
gunzip "$TMP/backup.sqlite.gz"

python3 - "$TMP/backup.sqlite" <<'PY'
import sqlite3, sys
con = sqlite3.connect(sys.argv[1])
res = con.execute("PRAGMA integrity_check").fetchone()[0]
cuentas = con.execute("SELECT COUNT(*) FROM users").fetchone()[0]
con.close()
if res != "ok":
    sys.exit(f"ERROR: el backup está corrupto: {res}")
print(f"Backup sano: {cuentas} cuenta(s)")
PY

# --- 2. Confirmar ------------------------------------------------------------
read -r -p "Esto REEMPLAZA la base actual por $NAME. ¿Seguro? (escribe si): " OK
[ "$OK" = "si" ] || { echo "Cancelado. No se ha tocado nada."; exit 0; }

# --- 3. Cambiar la base ------------------------------------------------------
# La app tiene que estar PARADA: si no, seguiría escribiendo en la base vieja.
docker compose stop app

STAMP=$(date -u +%Y%m%dT%H%M%SZ)
for f in app.sqlite app.sqlite-wal app.sqlite-shm; do
  [ -e "$DB_DIR/$f" ] && mv "$DB_DIR/$f" "$DB_DIR/$f.antes-$STAMP"
done
cp "$TMP/backup.sqlite" "$DB_DIR/app.sqlite"

docker compose start app
echo "Restaurado. La base anterior quedó en $DB_DIR/app.sqlite.antes-$STAMP"
echo "Comprueba: docker compose ps   (espera a 'healthy')"
