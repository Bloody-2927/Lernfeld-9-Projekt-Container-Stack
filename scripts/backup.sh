#!/usr/bin/env bash
# Sicherung der Datenbanken und Volumes (Pflichtenheft Kap. 7.3). STATUS: am 08.12.2026 im Nachbau der Firewall-VM geprüft (Sicherung, Änderung, Wiederherstellung mit Markerdaten).
# Aufruf im Repo-Ordner: bash scripts/backup.sh [Zielordner]
# Das Ziel soll AUSSERHALB der VM liegen (z. B. per scp auf den Windows-PC kopieren); hier wird lokal gesichert.
# Die Sicherung enthält Datenbankinhalte und Benutzerdaten, aber keine .env. Wiederherstellung: scripts/restore.sh (benötigt eine vorhandene .env).
set -euo pipefail
umask 077
cd "$(dirname "$0")/.."
set -a; . ./.env; set +a

BASE="${1:-./backups}"
STAMP="$(date +%Y%m%d-%H%M%S)"
TMP="$BASE/.tmp-$STAMP"
DEST="$BASE/backup-$STAMP"
KEEP=7
mkdir -p "$TMP"
trap 'rm -rf "$TMP"' EXIT

# Datenbanken konsistent per Dump, inklusive Benutzer und Rechte (mysql-Systemdatenbank), nicht per Dateikopie.
# Das Kennwort steht im Aufruf von 'docker compose exec' und ist während des Laufs in der Prozessliste des Hosts sichtbar (im Labor hingenommen).
docker compose exec -T -e MYSQL_PWD="${MARIADB_ROOT_PASSWORD}" db mariadb-dump -uroot --single-transaction --all-databases --routines --events > "$TMP/db.sql"
[ -s "$TMP/db.sql" ] || { echo "FEHLER: Datenbank-Dump ist leer, Sicherung abgebrochen."; exit 1; }

# Volumes als tar. Die Projektnamen-Vorsilbe stammt aus "name:" in compose.yml.
# Hinweis: kuma-data enthält SQLite; für einen sicher konsistenten Stand vorher "docker compose stop kuma" ausführen.
for v in ftp-data smb-data kuma-data nextcloud-data grafana-data portainer-data pihole-data caddy-data; do
  docker run --rm -v "lf9-lab_${v}:/data:ro" -v "$(cd "$TMP" && pwd):/backup" debian:bookworm-slim \
    tar czf "/backup/${v}.tar.gz" -C /data .
done

# Die .env (Kennwörter) wird bewusst NICHT mitgesichert. Sie bleibt im Passwortmanager bzw. auf der VM; ohne sie startet der Stack nach einer Wiederherstellung nicht.

mv "$TMP" "$DEST"
trap - EXIT
# nur die letzten $KEEP Stände behalten, nur Ordner mit dem eigenen Namensmuster
ls -1dt "$BASE"/backup-*/ 2>/dev/null | tail -n +$((KEEP + 1)) | while IFS= read -r d; do rm -rf "$d"; done
echo "Sicherung abgelegt in $DEST"
