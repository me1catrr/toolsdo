#!/usr/bin/env bash
# otro-ordenador.sh: simula que, desde otro Mac, alguien ha subido un commit al remoto
# de prácticas (remoto-eeg-mini.git). Sirve para practicar fetch, «behind» y pull.
# No toca tu copia eeg-mini: trabaja en un clon temporal que deja en otro-mac/.
#
# Uso:  bash ~/Proyectos/toolsdo/practicas/otro-ordenador.sh
set -euo pipefail
BASE="${TOOLSDO_PRACTICAS:-$HOME/toolsdo-practicas}"
R="$BASE/remoto-eeg-mini.git"
O="$BASE/otro-mac"
[ -d "$R" ] || { echo "✗ No existe $R: ejecuta antes crear-practica.sh" >&2; exit 1; }
[ -e "$O" ] && { echo "✗ Ya existe $O: este paso solo se hace una vez por práctica." >&2; exit 1; }

git clone -q "$R" "$O"
cd "$O"
cat >> README.md <<'EOF'

## Cómo citar
Proyecto de prácticas sintético de ToolsDo. Sin datos reales.
EOF
fecha="2026-12-08T18:30:00+01:00"
git add README.md
GIT_AUTHOR_DATE="$fecha" GIT_COMMITTER_DATE="$fecha" \
  git -c user.name="Practicas ToolsDo (despacho)" -c user.email="practicas@toolsdo.invalid" \
  commit -q -m "Añade cómo citar el proyecto (hecho en el despacho)"
git push -q origin main
echo "✓ El «Mac del despacho» ha subido un commit a main en el remoto."
echo "  Vuelve a eeg-mini y comprueba qué ha cambiado sin tocar aún tus ficheros."
