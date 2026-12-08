#!/usr/bin/env bash
# Wiederherstellung aus einer Sicherung von scripts/backup.sh. STATUS: am 08.12.2026 im Nachbau vollständig mit Markerdaten geprüft, danach Neustart von db; am selben Tag auch auf leere Volumes (nach 'docker compose down -v').
# Aufruf im Repo-Ordner: bash scripts/restore.sh backups/backup-JJJJMMTT-HHMMSS
# Achtung: überschreibt die Daten der Volumes und der Datenbank. Der Stack wird dafür gestoppt.
# Die .env muss die vom Zeitpunkt der Sicherung sein: der Dump enthält die Konten der Datenbank mit den damaligen Kennwörtern.
# Mit einer neu erzeugten .env (setup.sh) passen die Kennwörter nach der Wiederherstellung nicht mehr.
set -euo pipefail
cd "$(dirname "$0")/.."
SRC="${1:?Aufruf: bash scripts/restore.sh <Sicherungsordner>}"
[ -f "$SRC/db.sql" ] || { echo "FEHLER: $SRC/db.sql fehlt oder ist nicht lesbar (eine mit sudo erzeugte Sicherung gehört root: dann mit sudo aufrufen)."; exit 1; }
[ -f .env ] || { echo "FEHLER: .env fehlt. Sie ist nicht Teil der Sicherung (Kennwörter); aus dem Passwortmanager oder einer anderen Kopie einsetzen."; exit 1; }
set -a; . ./.env; set +a

# Archive vor jeder Änderung auf Lesbarkeit prüfen: ein beschädigtes Archiv fiele sonst erst nach dem Leeren des Volumes auf
for f in "$SRC"/*.tar.gz; do
  [ -f "$f" ] || continue
  gzip -t "$f" 2>/dev/null || { echo "FEHLER: $f ist nicht lesbar (beschädigt oder abgeschnitten). Nichts wurde verändert."; exit 1; }
done

# Anmeldung als root vor jeder Änderung prüfen: ein falsches Kennwort fiele sonst erst auf, wenn die Volumes schon überschrieben sind.
# Läuft db nicht, wird abgebrochen und nicht gestartet: vor der Rückfrage ändert das Skript nichts.
# </dev/null: sonst liest 'docker compose exec' die Antwort auf die Rückfrage weg, wenn sie per Pipe kommt (echo ja | ...).
[ -n "$(docker compose ps --status running -q db)" ] || { echo "FEHLER: Dienst db läuft nicht, die Anmeldung an der Datenbank lässt sich nicht prüfen. Zuerst 'docker compose up -d db', etwa eine Minute warten, dann erneut aufrufen. Nichts wurde verändert."; exit 1; }
docker compose exec -T -e MYSQL_PWD="${MARIADB_ROOT_PASSWORD}" db mariadb -uroot -e 'SELECT 1' </dev/null >/dev/null 2>&1 || { echo "FEHLER: Anmeldung als root an der Datenbank mit dem Kennwort aus .env gelingt nicht (falsche .env, oder db startet noch). Nichts wurde verändert."; exit 1; }

read -r -p "Daten in den Volumes und der Datenbank werden überschrieben. Fortfahren? (ja/nein) " a
[ "$a" = "ja" ] || { echo "Abgebrochen."; exit 1; }

docker compose stop
# Fehlende Volumes (nach 'down -v') legt Compose an: von 'docker run -v' angelegt trügen sie kein Compose-Label, und 'down -v' ließe sie später stehen
docker compose up --no-start
for v in ftp-data smb-data kuma-data nextcloud-data grafana-data portainer-data pihole-data caddy-data; do
  [ -f "$SRC/${v}.tar.gz" ] || { echo "Übersprungen (fehlt): ${v}"; continue; }
  docker run --rm -v "lf9-lab_${v}:/data" -v "$(cd "$SRC" && pwd):/backup:ro" debian:bookworm-slim \
    sh -c "rm -rf /data/* /data/.[!.]* 2>/dev/null; tar xzf /backup/${v}.tar.gz -C /data"
done

docker compose up -d db
n=0
# Warten mit der root-Anmeldung statt mit healthcheck.sh: das Healthcheck-Konto kann nach einer früheren Wiederherstellung nicht mehr passen (siehe unten)
until docker compose exec -T -e MYSQL_PWD="${MARIADB_ROOT_PASSWORD}" db mariadb -uroot -e 'SELECT 1' >/dev/null 2>&1; do
  n=$((n + 1))
  [ "$n" -le 60 ] || { echo "FEHLER: db ist nach 60 Versuchen (rund 2 Minuten) nicht bereit, siehe 'docker compose logs db'. Die Volumes sind zurückgespielt, die Datenbank noch nicht; die übrigen Dienste bleiben gestoppt."; exit 1; }
  sleep 2
done
# Der Dump enthält die Konten (Systemdatenbank mysql). FLUSH PRIVILEGES setzt sie sofort in Kraft, nicht erst beim nächsten Neustart von db.
{ cat "$SRC/db.sql"; echo 'FLUSH PRIVILEGES;'; } | docker compose exec -T -e MYSQL_PWD="${MARIADB_ROOT_PASSWORD}" db mariadb -uroot
# Ab hier gelten die Kennwörter aus der Sicherung. Das Kennwort des Healthcheck-Kontos steht aber in db-data (.my-healthcheck.cnf) und
# nicht in der Sicherung: nach einer Wiederherstellung auf ein neues Volume passte es nicht mehr, db würde nach dem nächsten Neustart unhealthy.
docker compose exec -T -e MYSQL_PWD="${MARIADB_ROOT_PASSWORD}" db sh -c '
  pw=$(sed -n "s/^password=//p" /var/lib/mysql/.my-healthcheck.cnf)
  for h in 127.0.0.1 ::1 localhost; do printf "ALTER USER healthcheck@\047%s\047 IDENTIFIED BY \047%s\047;\n" "$h" "$pw"; done | mariadb -uroot' \
  || { echo "FEHLER: Das Healthcheck-Konto der Datenbank ließ sich nach dem Einspielen nicht angleichen, die Meldung von mariadb steht darüber. Bei 'Access denied' für root stammt die .env nicht vom Zeitpunkt der Sicherung: die .env von damals einsetzen und erneut aufrufen. Die übrigen Dienste bleiben gestoppt."; exit 1; }
docker compose up -d
echo "Wiederherstellung abgeschlossen. Danach: bash tests/run-tests.sh"
