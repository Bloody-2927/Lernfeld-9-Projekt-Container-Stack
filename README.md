# lf9-lab – Übungslabor Kopernikus Hochschule (LF 9, 11IT2B)

Docker-Stack und Skripte für den Laborübungsplatz der Heiner-IT Systems GmbH.
Projektleitung: Team Heiner-IT Systems. Abgabe: 12.12.2026.
Grundlage: Pflichtenheft V1.5 (Zonenmodell, Adressplan 10.20.x, Regelwerk) und logischer Netzwerkplan V1.5, Stand 08.12.2026.

## Aufbau

| Zone | Netz | Dienste |
|---|---|---|
| 10 Clients | 192.168.10.0/24 | Windows-PC .10, lf9-client-gui .13 (Desktop mit Browser, Pflicht), lf9-client1 .11 und lf9-client2 .12 (freiwillig), Firewall-VM .1 |
| 20 Web | 10.20.20.0/24 | Caddy .2, Pi-hole .3, nginx .4 (www, web2, intern, Minispiel), Nextcloud .5, Adminer .6 |
| 30 Infrastruktur | 10.20.30.0/24 | bind9 .2, Uptime Kuma .3, Grafana .4, Loki .5, Promtail .6, Homepage .8, Portainer .9 |
| 40 Fileserver | 10.20.40.0/24 | vsftpd .2, Samba .3 |
| 50 Datenbank | 10.20.50.0/24 | MariaDB .2 |

## Stand

Stand 08.12.2026. Geprüft wurde auf zwei Wegen: direkt auf Docker Desktop (ohne Firewall, Test-Client in allen Zonen) und in einer nachgebauten Firewall-VM (Debian 12 mit systemd und eigenem Docker in einem privilegierten Container mit eigenem Netz-Namensraum, `eth0` Uplink, `eth1` Client-Netz, Client 192.168.10.13). Der Nachbau nutzt den Kernel von WSL2 und keinen Hypervisor.

| Teil | Stand |
|---|---|
| 15 Dienste in `compose.yml` (bind9, nginx, vsftpd, Samba, MariaDB, Uptime Kuma, Caddy, Pi-hole, Nextcloud, Adminer, Grafana, Loki, Promtail, Homepage, Portainer) | gebaut, `tests/run-tests.sh` hat 59 Prüfungen. Frischer Stack mit leeren Volumes im Nachbau (08.12.2026, Erstkonten automatisch, danach `scripts/erstkonten.sh`): 59 bestanden, 0 fehlgeschlagen, 0 offen. Docker Desktop mit den früher von Hand angelegten Konten: 59 von 59 (07.12.2026 und erneut am 08.12.2026). Vor der Automatik lieferte ein frischer Stack 57 bestanden und 2 `[OFFEN]` (Erstkonten Nextcloud und Portainer) |
| Erstkonten (`scripts/erstkonten.sh`, Nextcloud und Portainer über `compose.yml`) | am 08.12.2026 im Nachbau auf leeren Volumes geprüft: Anmeldung als `admin` an Nextcloud (HTTP 200, auch über Caddy), Portainer (200) und Kuma gelingt, ein falsches Kennwort wird abgelehnt (401, 422, Kuma meldet Fehler), ein zweiter Aufruf ändert nichts. Auf Docker Desktop bleiben vorhandene Konten unverändert. Nur per API geprüft, nicht im Browser |
| `setup.sh` | im Nachbau am 07.12.2026 durchgelaufen, am 08.12.2026 als zweiter Lauf mit der Zeile `systemctl reload nftables` (Rückgabewert 0, Regeln geladen); ein Erstlauf der jetzigen Fassung auf einem frischen System steht aus (am 07.12.: der erste Versuch brach an der Namensauflösung der Testumgebung ab, der zweite lief durch), nach einem Neustart kommen nftables und alle 15 Container von selbst hoch |
| `nftables/lab.nft`, Routing zwischen den Zonen | im Nachbau geprüft: 113 von 113 Verbindungsproben wie erwartet (je accept-Regel mindestens ein Positivtest, je Zonenpaar ohne Regel ein Negativtest), dazu 69 Funktionsprüfungen vom Client-Netz über die Firewall (Namen, Caddy, FTP passiv, SMB, Datenbank, Kuma-Ziele, Logs). In der echten VM noch nicht geprüft; im Nachbau fehlen die Logzeilen `FW-REJECT`, `FW-DROP`, `FW-INPUT-DROP` im Kernel-Log (im Container nicht sichtbar) |
| `scripts/backup.sh`, `scripts/restore.sh` | am 08.12.2026 im Nachbau vollständig mit Markerdaten geprüft (Datenbank, FTP, SMB, Nextcloud, Pi-hole, Grafana), danach Neustart von `db`; nach `docker compose down -v` nur die frühere Fassung von `restore.sh` |
| `compose.desktop.yml`, `ssh/Dockerfile` (Zusatz für Docker Desktop) | am 08.12.2026 auf Docker Desktop geprüft: alle Adressen an 127.0.0.1 antworten, SSH-Anmeldung als `labor`, falsches Kennwort und root abgelehnt, `tests/run-tests.sh` dabei 59 von 59. Nur mit curl und ssh geprüft, nicht mit Browser und PuTTY |
| `scripts/windows/01-hyperv-setup.ps1`, `scripts/windows/map-shares.cmd` | **nicht ausgeführt**, nur Parser und Durchsicht. Erste Ausführung in der echten Umgebung |
| Echte Firewall-VM (Hyper-V oder VirtualBox), Windows-PC und Client-VM als Clients | **steht aus** |

**Erstkonten (automatisch):** Uptime Kuma, Nextcloud und Portainer bekommen bei jedem frischen Aufbau (leere Volumes) das Konto `admin` mit dem Laborkennwort `Labor-2026-LF9` (`LAB_ADMIN_PASSWORD` in `.env`, siehe „Bekannte Risiken“). Nextcloud (Datenbank 10.20.50.2) und Portainer legen es beim ersten Start selbst an, Kuma über `bash scripts/erstkonten.sh` nach `docker compose up -d --build`. Das Skript wartet auf Kuma und Nextcloud, prüft Portainer, meldet den Stand und ändert vorhandene Konten nicht. Fehlt `LAB_ADMIN_PASSWORD` in einer älteren `.env`, die Zeile aus `.env.example` übernehmen, sonst startet der Stack nicht.

**Von Hand einzurichten:** die Kuma-Monitore. Grafana braucht kein Erstkonto: Benutzer `admin`, Kennwort aus `.env` (`GRAFANA_ADMIN_PASSWORD`). Ein Nextcloud-Volume, das vor dieser Fassung ohne Konto gestartet wurde, richtet die Automatik nicht nach: dort das Konto im Browser anlegen. Portainer legt `admin` bei jedem Start an, solange noch kein Admin-Konto besteht, auch auf einem älteren Volume (geprüft mit 2.45.3).

## Lokaler Test (Docker Desktop, ohne VM)

```bash
cp .env.example .env        # Passwörter ersetzen (CHANGE_ME), .env wird nicht committet
docker compose --profile test up -d --build
bash scripts/erstkonten.sh  # Konto admin für Kuma anlegen, auf Nextcloud und Portainer warten
bash tests/run-tests.sh     # Tests T-01 bis T-06, T-12 und T-16 bis T-19, Pflichtenheft Kapitel 11
                            # startet den Test-Client (Profil test) selbst; [OFFEN] = fehlendes Erstkonto, kein Fehler
docker compose --profile test down       # Container stoppen (Daten bleiben in den Volumes)
docker compose --profile test down -v    # zusätzlich Volumes löschen
```

Der Test-Client (`--profile test`) hängt in allen Zonen. Firewall und Routing zwischen den Zonen gibt es lokal nicht.

## Betrieb auf Docker Desktop (Browser und SSH am eigenen PC)

Zusatzdatei `compose.desktop.yml`: veröffentlicht einige Weboberflächen und einen SSH-Sprung-Container am PC, auf dem Docker läuft. Sie greift nur, wenn sie ausdrücklich angegeben wird. Administratorrechte und Einträge in der hosts-Datei sind nicht nötig.

```bash
# einmalig: .env wie im Abschnitt davor anlegen und alle Werte setzen, auch SSH_LABOR_PASSWORD; Image des Test-Clients bauen
docker compose --profile test build client
# Start
docker compose -f compose.yml -f compose.desktop.yml up -d --build
# Stopp (Daten bleiben in den Volumes)
docker compose -f compose.yml -f compose.desktop.yml --profile test stop
# Abbau (mit beiden Dateien, sonst bleibt lf9-ssh stehen und die Netze lassen sich nicht entfernen)
docker compose -f compose.yml -f compose.desktop.yml --profile test down
```

| Adresse am PC | Dienst |
|---|---|
| http://127.0.0.1:8081/ | nginx, Website 1 (`www`), Minispiel unter `/spiel/` |
| http://127.0.0.1:8082/ | nginx, Website 2 (`web2`) |
| http://127.0.0.1:8083/ | Startportal (Homepage) |
| http://127.0.0.1:3001/ | Uptime Kuma |
| http://127.0.0.1:3000/ | Grafana (Benutzer `admin`, Kennwort `GRAFANA_ADMIN_PASSWORD` aus `.env`) |
| `ssh -p 2222 labor@127.0.0.1` | Sprung-Container `lf9-ssh` (10.20.x.251 in jeder Zone, DNS über bind9) |

SSH: `ssh -p 2222 labor@127.0.0.1` oder PuTTY mit Host `127.0.0.1`, Port `2222`, Benutzer `labor`. Das Kennwort steht in `.env` unter `SSH_LABOR_PASSWORD`. `labor` hat kein sudo, root kann sich nicht anmelden, der Container hat keinen Docker-Socket. Die Host-Schlüssel entstehen bei jedem neu angelegten Container neu; meldet ssh danach einen geänderten Schlüssel: `ssh-keygen -R "[127.0.0.1]:2222"`.

Tests aus der SSH-Sitzung (Werkzeuge des Test-Clients: dig, curl, lftp, smbclient):

```bash
dig +short www.kopernikus-lab.lokal                                         # 10.20.20.4
curl -s -o /dev/null -w '%{http_code}\n' http://intern.kopernikus-lab.lokal/   # 200 (Labor-Inneres)
smbclient //files.kopernikus-lab.lokal/pub -N -m SMB3 -c ls                 # README.txt
```

Grenzen:

- Alle Ports hängen nur an 127.0.0.1, von anderen Rechnern aus ist nichts erreichbar.
- Die Firewall der Abgabe (`nftables/lab.nft`) wird dabei nicht durchlaufen: der Sprung-Container hängt wie der Test-Client in allen Zonen. Zonentrennung und Regelwerk zeigt nur die Firewall-VM.
- `compose.desktop.yml` gehört nicht zum Aufbau in der Firewall-VM und der Dienst `ssh` zählt nicht zu den 15 Diensten.
- `intern` bleibt für den Browser am PC gesperrt (Port 80 des nginx wird nicht veröffentlicht), die Seite ist nur aus der SSH-Sitzung abrufbar. Nextcloud, Portainer, Adminer und Pi-hole haben keinen Port am PC. Die Links im Startportal zeigen auf `*.kopernikus-lab.lokal` und lösen im Browser des PCs nicht auf.
- Ein späteres `docker compose up -d` ohne die Zusatzdatei legt nginx, Homepage, Kuma und Grafana ohne Ports neu an; `lf9-ssh` läuft dann weiter, bis er gestoppt wird.

## Aufbau der Firewall-VM (Hyper-V oder VirtualBox)

1. Debian-12-Netinst-ISO herunterladen (amd64).
2. Hyper-V: PowerShell **als Administrator**, `scripts\windows\01-hyperv-setup.ps1 -IsoPath <ISO> [-WithClients]` (Switch `labnet-intern`, Route 10.20.0.0/16, VM `lf9-fw`). VirtualBox: VM von Hand mit zwei Adaptern anlegen (NAT und internes Netz). Unter VirtualBox nicht getestet: `setup.sh` und `lab.nft` erwarten die Adapternamen `eth0` und `eth1`; heißen sie anders (zum Beispiel `enp0s3`), bricht `setup.sh` ab.
3. Debian installieren (nur SSH-Server und Systemwerkzeuge). `eth0` = DHCP (Default Switch), `eth1` = 192.168.10.1/24 statisch.
4. In der VM: `sudo apt-get install -y git`, Repo klonen, `sudo ./setup.sh` (installiert Docker und nftables, legt `.env` mit Zufallswerten an, falls sie fehlt; `LAB_ADMIN_PASSWORD` bleibt der Laborwert), dann `sudo docker compose up -d --build`, `sudo bash scripts/erstkonten.sh` und `sudo bash tests/run-tests.sh`. In der VM brauchen alle Docker-Befehle `sudo`.
5. Machbarkeitstest 1.0: vom PC `ping 192.168.10.1` und TCP-Zugriff auf einen Container (z. B. `curl http://10.20.20.4`).

Hinweise aus dem Test im Nachbau:

- Regeln nach einer Änderung mit `sudo install -m 0644 nftables/lab.nft /etc/nftables.d/lab.nft` kopieren und mit `sudo systemctl reload nftables` laden. `restart` startet Docker und alle Container neu.
- Aus den Zonen und aus dem Client-Netz führt kein Weg ins Internet. Pi-hole hat deshalb keine Blocklisten, und Client-VMs brauchen für die Paketinstallation vorübergehend einen zweiten Adapter.
- FTP läuft nur im Passivmodus (Ports 21100 bis 21110).

## Sicherung und Wiederherstellung

`sudo bash scripts/backup.sh` sichert die Datenbanken (mit Konten und Rechten) und acht Volumes nach `backups/`, `sudo bash scripts/restore.sh backups/backup-<Zeitstempel>` spielt einen Stand zurück. Vor der Rückfrage prüft `restore.sh` die Archive und die Anmeldung als root an der laufenden Datenbank und bricht ab, bevor etwas verändert ist. Läuft `db` nicht (zum Beispiel nach `docker compose down -v`), vorher `sudo docker compose up -d db` und etwa eine Minute warten.

Die `.env` ist nicht Teil der Sicherung und muss die vom Zeitpunkt der Sicherung sein: Der Dump enthält die Konten der Datenbank mit den damaligen Kennwörtern, sie gelten nach der Wiederherstellung sofort. Mit einer neu erzeugten `.env` (neuer Lauf von `setup.sh` ohne vorhandene `.env`) passen die Kennwörter nicht, und die Dienste kommen nicht mehr an die Datenbank. Die `.env` deshalb getrennt aufbewahren (Passwortmanager).

## Bekannte Risiken

Für ein abgeschlossenes Übungslabor hingenommen, nicht für ein Netz mit fremden Geräten:

- Portainer hat den Docker-Socket schreibbar eingebunden und ist unverschlüsselt (HTTP) erreichbar. Wer Portainer bedient, steuert alle Container der Firewall-VM. Die einzige Sperre ist die Absenderadresse in Caddy (`docker.kopernikus-lab.lokal` nur von 192.168.10.11 bis .13 und aus 10.20.0.0/16).
- Die Web-Konten `admin` von Kuma, Nextcloud und Portainer haben ein gemeinsames Standardkennwort, das in diesem öffentlichen Repository steht (`LAB_ADMIN_PASSWORD`). Das ist nur in einer abgeschlossenen Übungsumgebung vertretbar: vor jedem anderen Einsatz in `.env` ändern, und zwar vor dem ersten Start, denn bestehende Konten übernehmen eine spätere Änderung nicht. Bei Nextcloud steht es zusätzlich als Umgebungsvariable im Container (`docker inspect`, Portainer). Der Stack darf deshalb nie aus einem fremden Netz oder dem Internet erreichbar sein: wer Portainer erreicht, steuert den Docker-Host.
- Bis `scripts/erstkonten.sh` gelaufen ist, legt das Kuma-Konto an, wer die Seite zuerst aufruft. Deshalb das Skript direkt nach dem Start des Stacks aufrufen.

## Dateien

- `compose.yml` – Netze (Zonen), Dienste, Volumes
- `compose.desktop.yml`, `ssh/` – Zusatz nur für Docker Desktop (Browser und SSH am eigenen PC), nicht Teil des Laborplatzes
- `bind9/`, `web/`, `ftp/`, `smb/`, `db/`, `caddy/`, `logging/`, `homepage/`, `client/` – Konfiguration je Dienst
- `nftables/lab.nft` – Regelwerk der Firewall-VM
- `scripts/` – Erstkonten (erstkonten.sh), Backup und Wiederherstellung (backup.sh, restore.sh), Hyper-V-Einrichtung, Mapping-Skript für Windows
- `tests/run-tests.sh` – automatisierte Tests

Keine Passwörter im Repository außer dem Laborkennwort der Web-Konten (`LAB_ADMIN_PASSWORD`): `.env` ist in `.gitignore`, Vorlage ist `.env.example`.
