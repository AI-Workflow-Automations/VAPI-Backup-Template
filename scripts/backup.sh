#!/bin/bash
set -euo pipefail

# =============================================================================
# VAPI Assistant & Tools Backup Script
# Ruft alle Assistenten, Tools und Structured Outputs von der VAPI API ab
# und speichert sie als individuelle JSON-Dateien im backup/ Ordner.
# =============================================================================

VAPI_BASE_URL="https://api.vapi.ai"
BACKUP_DIR="backup"
ASSISTANTS_DIR="${BACKUP_DIR}/assistants"
TOOLS_DIR="${BACKUP_DIR}/tools"
STRUCTURED_OUTPUTS_DIR="${BACKUP_DIR}/structured-outputs"
PAGE_LIMIT=100

# Prüfe ob VAPI_API_KEY gesetzt ist
if [ -z "${VAPI_API_KEY:-}" ]; then
  echo "FEHLER: VAPI_API_KEY ist nicht gesetzt."
  exit 1
fi

# Prüfe ob jq installiert ist
if ! command -v jq &>/dev/null; then
  echo "FEHLER: jq ist nicht installiert."
  exit 1
fi

# Verzeichnisse erstellen
mkdir -p "$ASSISTANTS_DIR" "$TOOLS_DIR" "$STRUCTURED_OUTPUTS_DIR"

# =============================================================================
# Funktion: Alle Objekte von einem VAPI-Endpunkt abrufen (mit Pagination)
# Argumente: $1 = Endpunkt (z.B. "assistant"), $2 = Zielverzeichnis
# =============================================================================
fetch_and_save() {
  local endpoint="$1"
  local target_dir="$2"
  local all_items="[]"
  local created_at_le=""
  local page=1

  echo "Rufe ${endpoint}s ab..."

  while true; do
    local url="${VAPI_BASE_URL}/${endpoint}?limit=${PAGE_LIMIT}"
    if [ -n "$created_at_le" ]; then
      url="${url}&createdAtLe=${created_at_le}"
    fi

    local response
    response=$(curl -s -f -w "\n%{http_code}" \
      -H "Authorization: Bearer ${VAPI_API_KEY}" \
      "$url") || {
      local exit_code=$?
      echo "FEHLER: API-Aufruf für ${endpoint} fehlgeschlagen (curl exit code: ${exit_code})"
      echo "URL: ${url}"
      exit 1
    }

    local http_code
    http_code=$(echo "$response" | tail -n1)
    local body
    body=$(echo "$response" | sed '$d')

    if [ "$http_code" != "200" ]; then
      echo "FEHLER: API antwortete mit HTTP ${http_code} für ${endpoint}"
      echo "$body"
      exit 1
    fi

    local count
    count=$(echo "$body" | jq 'length')
    echo "  Seite ${page}: ${count} ${endpoint}(s) abgerufen"

    if [ "$count" -eq 0 ]; then
      break
    fi

    # Items zur Gesamtliste hinzufügen
    all_items=$(echo "$all_items" "$body" | jq -s '.[0] + .[1]')

    # Wenn weniger als PAGE_LIMIT Items, sind wir fertig
    if [ "$count" -lt "$PAGE_LIMIT" ]; then
      break
    fi

    # Cursor für nächste Seite: ältestes createdAt aus dieser Seite
    created_at_le=$(echo "$body" | jq -r 'sort_by(.createdAt) | .[0].createdAt')
    page=$((page + 1))
  done

  local total
  total=$(echo "$all_items" | jq 'length')
  echo "  Gesamt: ${total} ${endpoint}(s)"

  # Aktuelle IDs sammeln (für Orphan-Detection)
  local current_ids
  current_ids=$(echo "$all_items" | jq -r '.[].id')

  # Individuelle Dateien schreiben
  echo "$all_items" | jq -c '.[]' | while IFS= read -r item; do
    local id
    id=$(echo "$item" | jq -r '.id')
    local target_file="${target_dir}/${id}.json"

    # Kanonisches JSON (sortierte Keys, 2-Space Indent)
    echo "$item" | jq -S '.' > "$target_file"
  done

  # Orphan-Detection: Dateien löschen die nicht mehr in der API existieren
  if [ -d "$target_dir" ]; then
    for file in "$target_dir"/*.json; do
      [ -f "$file" ] || continue
      local file_id
      file_id=$(basename "$file" .json)
      if ! echo "$current_ids" | grep -qx "$file_id"; then
        echo "  Entferne verwaiste Datei: ${file}"
        rm "$file"
      fi
    done
  fi

  echo "  ${endpoint}s gespeichert in ${target_dir}/"
}

# =============================================================================
# Funktion: Objekte mit seitenbasierter Pagination abrufen (structured-output)
# Response-Format: { results: [...], metadata: { totalItems, currentPage, ... } }
# Argumente: $1 = Endpunkt, $2 = Zielverzeichnis
# =============================================================================
fetch_paged_and_save() {
  local endpoint="$1"
  local target_dir="$2"
  local all_items="[]"
  local page=1

  echo "Rufe ${endpoint}s ab..."

  while true; do
    local url="${VAPI_BASE_URL}/${endpoint}?limit=${PAGE_LIMIT}&page=${page}&sortOrder=DESC"

    local response
    response=$(curl -s -f -w "\n%{http_code}" \
      -H "Authorization: Bearer ${VAPI_API_KEY}" \
      "$url") || {
      local exit_code=$?
      echo "FEHLER: API-Aufruf für ${endpoint} fehlgeschlagen (curl exit code: ${exit_code})"
      echo "URL: ${url}"
      exit 1
    }

    local http_code
    http_code=$(echo "$response" | tail -n1)
    local body
    body=$(echo "$response" | sed '$d')

    if [ "$http_code" != "200" ]; then
      echo "FEHLER: API antwortete mit HTTP ${http_code} für ${endpoint}"
      echo "$body"
      exit 1
    fi

    # Results aus dem verschachtelten Response extrahieren
    local results
    results=$(echo "$body" | jq '.results // []')
    local count
    count=$(echo "$results" | jq 'length')
    local total_items
    total_items=$(echo "$body" | jq '.metadata.totalItems // 0')

    echo "  Seite ${page}: ${count} ${endpoint}(s) abgerufen (${total_items} gesamt)"

    if [ "$count" -eq 0 ]; then
      break
    fi

    all_items=$(echo "$all_items" "$results" | jq -s '.[0] + .[1]')

    # Prüfen ob alle Items abgerufen wurden
    local fetched
    fetched=$(echo "$all_items" | jq 'length')
    if [ "$fetched" -ge "$total_items" ]; then
      break
    fi

    page=$((page + 1))
  done

  local total
  total=$(echo "$all_items" | jq 'length')
  echo "  Gesamt: ${total} ${endpoint}(s)"

  # Aktuelle IDs sammeln (für Orphan-Detection)
  local current_ids
  current_ids=$(echo "$all_items" | jq -r '.[].id')

  # Individuelle Dateien schreiben
  echo "$all_items" | jq -c '.[]' | while IFS= read -r item; do
    local id
    id=$(echo "$item" | jq -r '.id')
    local target_file="${target_dir}/${id}.json"
    echo "$item" | jq -S '.' > "$target_file"
  done

  # Orphan-Detection
  if [ -d "$target_dir" ]; then
    for file in "$target_dir"/*.json; do
      [ -f "$file" ] || continue
      local file_id
      file_id=$(basename "$file" .json)
      if ! echo "$current_ids" | grep -qx "$file_id"; then
        echo "  Entferne verwaiste Datei: ${file}"
        rm "$file"
      fi
    done
  fi

  echo "  ${endpoint}s gespeichert in ${target_dir}/"
}

# =============================================================================
# Hauptprogramm
# =============================================================================
echo "=== VAPI Backup gestartet: $(date -u +"%Y-%m-%d %H:%M:%S UTC") ==="

fetch_and_save "assistant" "$ASSISTANTS_DIR"
fetch_and_save "tool" "$TOOLS_DIR"
fetch_paged_and_save "structured-output" "$STRUCTURED_OUTPUTS_DIR"

echo "=== VAPI Backup abgeschlossen ==="
