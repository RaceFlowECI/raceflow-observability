#!/usr/bin/env bash
# Verificación rápida del stack — ejecutar tras docker compose up -d
set -euo pipefail

PROM="http://localhost:9091"  # puerto del host; entre contenedores sigue siendo 9090
GRAF="http://localhost:3000"
LOKI="http://localhost:3100"
TEMPO="http://localhost:3200"
AM="http://localhost:9093"

ok()  { echo "  [OK]   $*"; }
fail(){ echo "  [FAIL] $*"; }
chk() { curl -sf "$1" > /dev/null 2>&1 && ok "$2" || fail "$2"; }

echo ""
echo "=== Stack RaceFlow Observabilidad ==="
echo ""
echo "Servicios:"
chk "$PROM/-/healthy"   "Prometheus"
chk "$GRAF/api/health"  "Grafana"
chk "$LOKI/ready"       "Loki"
chk "$TEMPO/ready"      "Tempo"
chk "$AM/-/healthy"     "Alertmanager"

echo ""
echo "Datasources Grafana:"
# El README pide guardar la contraseña en .env; Compose la lee de ahí pero el
# shell no, así que se toma del .env si no está exportada.
if [ -z "${GRAFANA_ADMIN_PASSWORD:-}" ] && [ -f "$(dirname "$0")/../.env" ]; then
  GRAFANA_ADMIN_PASSWORD=$(grep -E '^GRAFANA_ADMIN_PASSWORD=' "$(dirname "$0")/../.env" | tail -1 | cut -d= -f2- | tr -d '"'"'"'')
fi
curl -sf -u "admin:${GRAFANA_ADMIN_PASSWORD:?Define GRAFANA_ADMIN_PASSWORD}" "$GRAF/api/datasources" 2>/dev/null \
  | jq -r '.[].name | "  " + .' || echo "  (no disponible)"

echo ""
echo "Targets Prometheus:"
curl -sf "$PROM/api/v1/targets" 2>/dev/null \
  | jq -r '.data.activeTargets[] | "  [\(.health)] \(.labels.job) \(.scrapeUrl)"' \
  || echo "  (no disponible)"

echo ""
echo "=== Listo ===" 
