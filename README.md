# VAPI Assistant Backup

Automatisches Backup aller VAPI Assistenten, Tools und Structured Outputs als JSON-Dateien in diesem GitHub Repository.

## Funktionsweise

- **Stündlicher Abruf**: Eine GitHub Action ruft alle 60 Minuten die VAPI API ab
- **Einzeldateien**: Jeder Assistent, jedes Tool und jedes Structured Output wird als eigene JSON-Datei gespeichert
- **Nur Änderungen**: Ein Commit wird nur erstellt, wenn sich tatsächlich etwas geändert hat
- **Orphan-Erkennung**: Gelöschte Assistenten/Tools werden automatisch aus dem Backup entfernt
- **Pagination**: Unterstützt mehr als 100 Assistenten/Tools

## Dateistruktur

```
backup/
├── assistants/
│   ├── {assistant-id-1}.json
│   └── ...
├── tools/
│   ├── {tool-id-1}.json
│   └── ...
└── structured-outputs/
    ├── {structured-output-id-1}.json
    └── ...
```

## Einrichtung

### 1. VAPI API Key

1. Öffne das [VAPI Dashboard](https://dashboard.vapi.ai)
2. Kopiere deinen API Key

### 2. GitHub Secret anlegen

1. Gehe zu diesem Repository → **Settings** → **Secrets and variables** → **Actions**
2. Klicke **New repository secret**
3. Name: `VAPI_API_KEY`
4. Value: Dein VAPI API Key
5. Klicke **Add secret**

### 3. Fertig!

Der Workflow läuft ab sofort automatisch jede Stunde.

## Manuell auslösen

1. Gehe zum Tab **Actions**
2. Wähle **VAPI Backup** in der linken Seitenleiste
3. Klicke **Run workflow** → **Run workflow**

## Technische Details

| Eigenschaft | Wert |
|---|---|
| Zeitplan | Jede volle Stunde (`0 * * * *`) |
| API-Endpunkte | `GET /assistant`, `GET /tool`, `GET /structured-output` |
| JSON-Format | Sortierte Keys, 2-Space Indent |
| Authentifizierung | `GITHUB_TOKEN` (automatisch), VAPI Bearer Token |
| Commit-Author | `github-actions[bot]` |
