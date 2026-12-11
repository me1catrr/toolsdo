#!/usr/bin/env bash
# copia.sh: copia completa y verificada de ToolsDo en iCloud (Claude/ToolsDo/copias/).
#
# Qué hace (nunca borra ni sobrescribe nada):
#   1. git bundle con todas las ramas y etiquetas: toolsdo-AAAA-MM-DD[-HHMM].bundle
#   2. git bundle verify sobre la copia recién creada.
#   3. Añade su huella SHA-256 a SHA256SUMS y comprueba TODAS las copias de la carpeta.
#   4. Si existe .copia-incluir (una ruta por línea, relativa al repo), empaqueta esos
#      ficheros no versionados en toolsdo-extra-….tar.gz y registra también su huella.
#      Solo lo que aparezca en esa lista expresamente autorizada; nunca credenciales.
#
# Uso:
#   scripts/copia.sh              crea la copia y verifica
#   scripts/copia.sh --simular    muestra lo que haría, sin tocar nada
#   scripts/copia.sh --verificar  solo comprueba las copias existentes
#
# Restaurar (en cualquier Mac):  git clone …/toolsdo-AAAA-MM-DD.bundle toolsdo
set -euo pipefail

ICLOUD="${CLAUDE_ICLOUD_DIR:-$HOME/Library/Mobile Documents/com~apple~CloudDocs/Claude}"
DESTINO="$ICLOUD/ToolsDo/copias"
MODO="${1:-copia}"

repo=$(git rev-parse --show-toplevel 2>/dev/null) || { echo "✗ Ejecútalo dentro del repo toolsdo." >&2; exit 1; }
cd "$repo"

verificar() {
  [ -f "$DESTINO/SHA256SUMS" ] || { echo "· Aún no hay copias que verificar."; return 0; }
  (cd "$DESTINO" && shasum -a 256 -c SHA256SUMS) || { echo "✗ Alguna copia no coincide con su huella." >&2; return 1; }
  echo "✓ Todas las copias coinciden con su huella SHA-256."
}

case "$MODO" in
  --verificar) verificar; exit $? ;;
  --simular|copia) ;;
  -h|--help) sed -n '2,19p' "$0"; exit 0 ;;
  *) echo "Opción desconocida: $MODO" >&2; exit 1 ;;
esac

git rev-parse --verify HEAD >/dev/null 2>&1 || { echo "✗ El repo no tiene commits todavía: no hay nada que copiar." >&2; exit 1; }
[ -d "$ICLOUD" ] || { echo "✗ No encuentro iCloud Drive/Claude en $ICLOUD" >&2; exit 1; }

sello=$(date +%Y-%m-%d)
nombre="toolsdo-$sello.bundle"
[ -e "$DESTINO/$nombre" ] && nombre="toolsdo-$sello-$(date +%H%M).bundle"
pendientes=$(git status --porcelain | wc -l | tr -d ' ')

if [ "$MODO" = "--simular" ]; then
  echo "Simulación (no se crea nada):"
  echo "  · bundle:  $DESTINO/$nombre ($(git rev-list --all --count) commits, $(git branch | wc -l | tr -d ' ') rama(s))"
  [ "$pendientes" -gt 0 ] && echo "  ! $pendientes fichero(s) con cambios sin commit NO entran en el bundle."
  [ -f .copia-incluir ] && echo "  · extra:   $(grep -cvE '^\s*(#|$)' .copia-incluir) ruta(s) de .copia-incluir"
  exit 0
fi

mkdir -p "$DESTINO"
[ "$pendientes" -gt 0 ] && echo "! Aviso: $pendientes fichero(s) con cambios sin commit no entran en la copia."

git bundle create "$DESTINO/$nombre" --all
git bundle verify "$DESTINO/$nombre" >/dev/null
echo "✓ Bundle creado y verificado: $nombre"
(cd "$DESTINO" && shasum -a 256 "$nombre" >> SHA256SUMS)

if [ -f .copia-incluir ]; then
  extra="toolsdo-extra-${nombre#toolsdo-}"; extra="${extra%.bundle}.tar.gz"
  rutas=()
  while IFS= read -r linea; do
    [[ "$linea" =~ ^[[:space:]]*(#|$) ]] && continue
    case "$linea" in *..*|/*) echo "✗ Ruta no permitida en .copia-incluir: $linea" >&2; exit 1 ;; esac
    [ -e "$linea" ] && rutas+=("$linea") || echo "! No existe, se omite: $linea"
  done < .copia-incluir
  if [ ${#rutas[@]} -gt 0 ]; then
    tar -czf "$DESTINO/$extra" "${rutas[@]}"
    (cd "$DESTINO" && shasum -a 256 "$extra" >> SHA256SUMS)
    echo "✓ Ficheros no versionados autorizados: $extra (${#rutas[@]} ruta(s))"
  fi
fi

verificar
