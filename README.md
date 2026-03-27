# VAPI Assistant Backup

Dieser Workflow sichert automatisch alle Assistenten, Tools und Structured Outputs eurer VAPI-Instanz als JSON-Dateien in ein privates GitHub-Repository.

Die Sicherung erfolgt vollautomatisch per GitHub Action ohne manuelles Eingreifen.

## Kernfunktionen

- **Automatische Sicherung** aller Assistenten, Tools und Structured Outputs als einzelne JSON-Dateien
- **Änderungserkennung**: Ein Commit wird nur erstellt, wenn sich tatsächlich etwas geändert hat
- **Orphan-Bereinigung**: Gelöschte Assistenten, Tools oder Structured Outputs werden automatisch aus dem Backup entfernt
- **Pagination**: Unterstützt große Datenmengen über mehrere API-Seiten hinweg

## Inhaltsverzeichnis

- [Voraussetzungen](#voraussetzungen)
- [Anweisungen](#anweisungen)
- [Einstellungen](#einstellungen)
- [Architekturprinzip](#architekturprinzip)
- [Dateistruktur im Repository](#dateistruktur-im-repository)

## Voraussetzungen

### Technische Voraussetzungen

- Zugriff auf eine VAPI-Instanz
- VAPI API Key (im [VAPI Dashboard](https://dashboard.vapi.ai) erzeugen/kopieren)
- GitHub-Account mit Berechtigung, ein Repository anzulegen
- Repository muss auf **Private** gesetzt werden

> **WARNUNG:** Auch wenn keine Klartext-Passwörter gespeichert werden, enthalten Backups sensible Metadaten (z.B. Namen, IDs, Konfigurationen). Nutzt dieses Repository nur privat.

### Technische Begriffe

- **GitHub Action**: Automatisierter Workflow, der auf GitHub-Runnern ausgeführt wird
- **GitHub Environment**: Konfigurationsumgebung für Secrets und Variablen
- **API Key**: Zugriffsschlüssel für die VAPI-Schnittstelle
- **JSON**: Dateiformat für die gesicherten Objekte
- **Cron**: Zeitplan-Syntax für die reguläre Ausführung
- **Pagination**: Abruf großer Datenmengen in mehreren Seiten

## Anweisungen

### 1) GitHub-Repository einrichten

1. Erstellt ein neues Repository auf GitHub (oder nutzt dieses als Vorlage/Fork).
2. Vergebt einen Namen, z.B. `vapi-assistant-backup`.
3. Setzt die Sichtbarkeit auf **Private**.

### 2) GitHub Environment anlegen

Das Environment stellt sicher, dass Secrets nur im Kontext `production` verfügbar sind.

1. Öffnet euer Repository auf GitHub.
2. Navigiert zu **Settings -> Environments**.
3. Klickt auf **New environment**.
4. Name: `production`
5. Mit **Configure environment** bestätigen.

> **WARNUNG:** Der Environment-Name muss exakt `production` (Kleinschreibung) lauten. Der Workflow referenziert ihn direkt.

### 3) Secret konfigurieren

Im Environment `production` wird folgendes Secret benötigt:

- **Name:** `VAPI_API_KEY`
- **Value:** Euer VAPI API Key

Pfad: **Settings -> Environments -> production -> Environment secrets -> Add environment secret**

### 4) VAPI API Key erstellen (falls noch nicht vorhanden)

1. Öffnet das [VAPI Dashboard](https://dashboard.vapi.ai).
2. Erstellt bzw. kopiert euren API Key.
3. Hinterlegt den Key als `VAPI_API_KEY` im Environment `production`.

### 5) Backup manuell auslösen

1. Öffnet den Tab **Actions** im Repository.
2. Wählt links **VAPI Backup**.
3. Klickt auf **Run workflow**.

Nach kurzer Laufzeit erscheint ein neuer Commit, sofern Änderungen erkannt wurden.

## Einstellungen

| Einstellung | Beschreibung |
|---|---|
| `VAPI_API_KEY` (Secret) | API-Schlüssel eurer VAPI-Instanz für Authentifizierung |
| Zeitplan (Cron) | Standard: `0 */4 * * *` (alle 4 Stunden); in `.github/workflows/vapi-backup.yml` anpassbar |
| Environment-Name | Muss `production` heissen |
| API-Endpunkte | `GET /assistant`, `GET /tool`, `GET /structured-output` |

Beispiele für Cron:

- `0 */1 * * *` -> stündlich
- `0 */4 * * *` -> alle 4 Stunden
- `0 0 * * *` -> täglich um Mitternacht

## Architekturprinzip

Dieser Workflow nutzt eine GitHub Action, die nach Zeitplan oder manuell gestartet wird:

1. **Checkout** - Das Repository wird auf dem GitHub-Runner ausgecheckt.
2. **Assistant-Backup** - Abruf über `GET /assistant`, Speicherung als einzelne JSON-Dateien in `backup/assistants/`.
3. **Tool-Backup** - Abruf über `GET /tool`, Speicherung in `backup/tools/`.
4. **Structured-Output-Backup** - Abruf über `GET /structured-output` mit seitenbasierter Pagination, Speicherung in `backup/structured-outputs/`.
5. **Orphan-Bereinigung** - JSON-Dateien, deren IDs nicht mehr in VAPI existieren, werden automatisch gelöscht.
6. **Commit & Push** - Commit nur bei echten Dateiänderungen.

Das ergibt eine versionierte, nachvollziehbare Sicherung:

- Historisierung aller Konfigurationsänderungen über die Git-History
- Schnelle Wiederherstellung einzelner Objekte aus JSON-Dateien
- Keine externen Abhängigkeiten außer GitHub Actions, `curl`, `jq` und der VAPI API

## Dateistruktur im Repository

```text
.
├── .github/
│   └── workflows/
│       └── vapi-backup.yml
├── backup/
│   ├── assistants/
│   │   ├── {assistant-id}.json
│   │   └── ...
│   ├── tools/
│   │   ├── {tool-id}.json
│   │   └── ...
│   └── structured-outputs/
│       ├── {structured-output-id}.json
│       └── ...
├── scripts/
│   └── backup.sh
└── README.md
```
