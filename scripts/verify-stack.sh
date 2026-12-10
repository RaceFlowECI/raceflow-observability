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
# shell no. Si no está exportada se pide a Compose el valor ya resuelto, que
# aplica las mismas reglas de comillas y escapes que recibe Grafana.
if [ -z "${GRAFANA_ADMIN_PASSWORD:-}" ]; then
  GRAFANA_ADMIN_PASSWORD=$(docker compose -f "$(dirname "$0")/../docker-compose.yml" config --format json 2>/dev/null \
    | jq -r '.services.grafana.environment.GF_SECURITY_ADMIN_PASSWORD // empty') || true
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
