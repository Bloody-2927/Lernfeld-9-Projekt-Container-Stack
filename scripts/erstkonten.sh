#!/usr/bin/env bash
# Erstkonten der Weboberflächen: Benutzer admin, Kennwort LAB_ADMIN_PASSWORD aus .env (Laborwert, siehe README "Bekannte Risiken").
# Aufruf im Repo-Ordner nach 'docker compose up -d --build': bash scripts/erstkonten.sh
# Nextcloud und Portainer legen ihr Konto beim ersten Start mit leerem Volume selbst an (compose.yml); hier wird auf Nextcloud gewartet und der Stand gemeldet.
# Uptime Kuma 1.x kennt dafür keine Umgebungsvariable: das Konto entsteht über die eigene Socket-Schnittstelle.
# Vorhandene Konten bleiben unverändert, ein zweiter Aufruf ändert nichts.
set -uo pipefail
# Git Bash unter Windows würde Pfade in Windows-Pfade umschreiben
export MSYS_NO_PATHCONV=1
cd "$(dirname "$0")/.."
set -a; . ./.env; set +a
: "${LAB_ADMIN_PASSWORD:?in .env setzen}"
RC=0

echo "== Uptime Kuma"
# Das Kennwort geht über die Standardeingabe, damit es nicht in der Prozessliste des Hosts steht.
# Rückgabewert 3 = Kuma nimmt noch keine Verbindung an (startet noch): bis zu 150 s warten.
for _ in $(seq 1 30); do
  out=$(docker compose exec -T kuma node -e '
    const pw = require("fs").readFileSync(0, "utf8").trim();
    const s = require("socket.io-client")("http://127.0.0.1:3001", { transports: ["websocket"] });
    s.on("connect_error", () => process.exit(3));
    setTimeout(() => process.exit(3), 10000);
    s.on("connect", () => s.emit("needSetup", (need) => {
      if (!need) { console.log("Konto vorhanden, nichts geändert"); process.exit(0); }
      s.emit("setup", "admin", pw, (r) => { console.log(r.ok ? "Konto admin angelegt" : "FEHLER: " + r.msg); process.exit(r.ok ? 0 : 1); });
    }));
  ' <<< "$LAB_ADMIN_PASSWORD" 2>&1); rc=$?
  [ "$rc" -eq 3 ] || break
  sleep 5
done
echo "  ${out:-FEHLER: Kuma nicht erreichbar}"
[ "$rc" -eq 0 ] || RC=1

echo "== Nextcloud"
# Die Installation beim ersten Start dauert ein bis zwei Minuten: bis zu 5 Minuten warten
for _ in $(seq 1 60); do
  nc=$(docker compose exec -T nextcloud curl -s --max-time 5 http://127.0.0.1/status.php 2>/dev/null)
  [ -n "$nc" ] && break   # Apache antwortet erst nach dem Installationsversuch: die erste Antwort ist endgültig
  sleep 5
done
if echo "$nc" | grep -q '"installed":true'; then echo "  eingerichtet"; else
  echo "  FEHLER: nicht eingerichtet. Das Konto entsteht nur beim ersten Start mit leerem Volume; sonst von Hand im Browser anlegen."; RC=1
fi

echo "== Portainer"
# wget endet mit 0 bei HTTP 204 (Admin-Konto existiert), sonst mit einem Fehler (404 = kein Konto)
if docker compose exec -T portainer wget -q -O /dev/null http://127.0.0.1:9000/api/users/admin/check 2>/dev/null; then echo "  Konto vorhanden"; else
  echo "  FEHLER: kein Admin-Konto. 'docker compose up -d --force-recreate portainer' legt es an, solange keines besteht."; RC=1
fi

exit $RC
