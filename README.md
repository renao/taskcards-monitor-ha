# taskboards-monitoring

Überwacht ein passwortgeschütztes [taskcards.de](https://www.taskcards.de/)-Board
auf Änderungen und sendet bei Aktualisierungen eine **Signal-Nachricht über Home
Assistant**.

taskcards.de bietet keine Benachrichtigungsfunktion. Dieses Projekt prüft das
Board regelmäßig über die GraphQL-API, erkennt neue, geänderte und entfernte
Karten und leitet Änderungen an einen Home-Assistant-Webhook weiter, der eine
Signal-Nachricht auslöst.

## Funktionsweise

```mermaid
flowchart LR
    cron[cron / monitor.sh] --> monitor[taskcards-monitor\nDocker-Container]
    monitor -->|GraphQL| tc[taskcards.de]
    monitor -->|Änderungen erkannt| webhook[HA-Webhook]
    webhook --> ha[Home Assistant\nAutomation]
    ha -->|notify.signal| signal[Signal]
    monitor -.->|Zustand| cache[(SQLite\n./cache)]
```

- Der Zustand des Boards wird in einer SQLite-Datenbank unter `./cache`
  gespeichert, damit zwischen den Läufen Änderungen erkannt werden können.
- Beim **ersten** Lauf wird nur die Ausgangsbasis gespeichert (keine
  Benachrichtigung).
- Eine Benachrichtigung wird nur gesendet, wenn tatsächlich Änderungen erkannt
  werden.

## Aufbau

| Pfad | Zweck |
| --- | --- |
| `docker-compose.yml` | Baut das (gepatchte) Monitor-Image und führt den Check aus |
| `monitor.sh` | Wrapper für cron: ein einzelner Check-Lauf |
| `.env.example` | Vorlage für Board-ID, Token, Passwort und Webhook-URL |
| `home-assistant/taskcards-automation.yaml` | HA-Automation: Webhook → `notify.signal` |
| `taskcards-monitor/` | [taskcards-monitor](https://github.com/molecode/taskcards-monitor) (als Submodule, um Passwort- und Webhook-Unterstützung ergänzt) |

## Voraussetzungen

- Docker + Docker Compose
- Eine Home-Assistant-Instanz mit eingerichtetem Signal-Versand
  (`signal_messenger` / `signal-cli-rest-api`, Dienst `notify.signal`)
- Board-ID, View-Token und Passwort des Boards

## Einrichtung

1. Repository inklusive Submodule klonen:

   ```bash
   git clone --recurse-submodules <repo-url>
   cd taskboards-monitoring
   ```

   (Bereits geklont? `git submodule update --init` nachziehen.)

2. Konfiguration anlegen und ausfüllen:

   ```bash
   cp .env.example .env
   chmod 600 .env
   ```

   In `.env` eintragen:

   | Variable | Beschreibung |
   | --- | --- |
   | `BOARD_ID` | Board-ID aus der Board-URL |
   | `VIEW_TOKEN` | Token aus dem Freigabe-Link (`...?token=...`) |
   | `TASKCARDS_PASSWORD` | **Optional** – Passwort des Boards; leer lassen bei Boards ohne Passwortschutz |
   | `HA_WEBHOOK_URL` | z. B. `http://<ha-host>:8123/api/webhook/taskcards_update` |

   > `TASKCARDS_PASSWORD` ist optional: Boards ohne Passwort (nur Token oder
   > öffentlich) funktionieren mit leerem Wert.

3. Cache-Verzeichnis anlegen (der Container läuft als UID 1000):

   ```bash
   mkdir -p cache
   ```

## Home Assistant einrichten

Die Automation aus `home-assistant/taskcards-automation.yaml` in Home Assistant
anlegen (Einstellungen → Automationen & Szenen → im YAML-Editor). Sie reagiert
auf den Webhook `taskcards_update` und ruft `notify.signal` mit der übermittelten
Nachricht auf. Heißt dein Signal-Dienst anders, den Dienstnamen entsprechend
anpassen.

Zustellung testen:

```bash
set -a && source .env && set +a
curl -X POST -H 'Content-Type: application/json' \
  -d '{"message":"Test von TaskCards-Monitor"}' "$HA_WEBHOOK_URL"
```

## Nutzung

Zugang prüfen (speichert keinen Zustand):

```bash
set -a && source .env && set +a
docker compose run --rm taskcards-monitor inspect "$BOARD_ID" --token "$VIEW_TOKEN"
```

Einen Check ausführen (speichert Zustand, sendet ggf. Benachrichtigung):

```bash
./monitor.sh
```

Weitere Befehle:

```bash
docker compose run --rm taskcards-monitor show "$BOARD_ID"       # aktueller Zustand
docker compose run --rm taskcards-monitor history "$BOARD_ID"    # Änderungsverlauf
```

## Regelmäßige Prüfung (cron)

Stündliche Prüfung per `crontab -e`:

```cron
0 * * * * /home/renao/devel/taskboards-monitoring/monitor.sh >> /home/renao/devel/taskboards-monitoring/cron.log 2>&1
```

## Verhältnis zu taskcards-monitor (Upstream)

Der eigentliche Monitor stammt aus dem Projekt
[molecode/taskcards-monitor](https://github.com/molecode/taskcards-monitor) und
wird hier als Submodule eingebunden. Für dieses Setup wurden ergänzt:

- **Passwort-Unterstützung** für Boards mit Token *und* Passwort
- **Webhook-Benachrichtigungen** (zusätzlich zu den bestehenden E-Mail-Benachrichtigungen)
- ein **Bugfix** in der Anzeige von Anhängen (`inspect`/`show`)

Diese Änderungen sind als getrennte Branches vorbereitet, um sie dem
Upstream-Projekt als Pull Requests anzubieten.
