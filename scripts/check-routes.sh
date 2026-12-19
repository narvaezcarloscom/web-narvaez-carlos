#!/usr/bin/env bash
# Aserciones de comportamiento de rutas y del switcher de idioma.
#
# Nacieron como verificación manual del PR #17 (2026-07-26): el switcher
# construía /es/en/about en TODA página en inglés porque usePathname() reporta el
# path interno reescrito por el middleware. Ese bug compilaba perfecto y el build
# pasaba — solo una aserción de comportamiento lo atrapa.
#
# Uso:  ./scripts/check-routes.sh [base_url]
# En CI: levantar `next start` primero y apuntar a localhost. NO apuntar a un
# preview de Vercel: están tras el SSO y todo responde 302 al login.

set -uo pipefail
BASE="${1:-http://localhost:3000}"
fail=0

check_status() {
  local path="$1" expected="$2"
  local got
  got=$(curl -s -o /dev/null -w '%{http_code}' "$BASE$path")
  if [ "$got" = "$expected" ]; then
    printf "  ✓ %-22s %s\n" "$path" "$got"
  else
    printf "  ✗ %-22s esperaba %s, dio %s\n" "$path" "$expected" "$got"
    fail=$((fail + 1))
  fi
}

check_switcher() {
  local path="$1" expected="$2"
  local got
  got=$(curl -s "$BASE$path" \
    | grep -oE '<a[^>]*data-track-prop-to="[a-z]{2}"[^>]*>' \
    | head -1 | grep -oE 'href="[^"]*"' | sed 's/href="//;s/"//')
  if [ "$got" = "$expected" ]; then
    printf "  ✓ %-22s -> %s\n" "$path" "$got"
  else
    printf "  ✗ %-22s esperaba %s, dio %s\n" "$path" "$expected" "${got:-(sin switcher)}"
    fail=$((fail + 1))
  fi
}

echo "Estados ($BASE)"
check_status "/"              200
check_status "/about"         200
check_status "/es"            200
check_status "/es/about"      200
# EN se sirve sin prefijo: /en/* es una URL duplicada y debe redirigir.
check_status "/en"            308
check_status "/en/about"      308
check_status "/en/work/sircon" 308
# Locale anidado: no es una URL real y nada debe generarla.
check_status "/es/en/about"   404

echo "Destino del switcher de idioma"
check_switcher "/"                "/es"
check_switcher "/about"           "/es/about"
check_switcher "/work/sircon"     "/es/work/sircon"
check_switcher "/es"              "/"
check_switcher "/es/about"        "/about"
check_switcher "/es/work/sircon"  "/work/sircon"

echo
if [ "$fail" -gt 0 ]; then
  echo "$fail aserción(es) fallida(s)"
  exit 1
fi
echo "Todas las aserciones de ruta pasaron"
