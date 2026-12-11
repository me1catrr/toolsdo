#!/usr/bin/env bash
# PreToolUse (Bash): segunda barrera de privacidad. ToolsDo solo usa datos sintéticos o
# públicos; bloquea (exit 2) cualquier orden que mencione carpetas de datos reales de los
# proyectos de investigación. Adaptado de ClaudeDo (bloquear-datos-privados.sh).
entrada=$(cat)
if printf '%s' "$entrada" | grep -Eqi 'datos[-_/\\]+(reales|privados)|/_real/|BRAIN/04_NeuroMIND'; then
  echo "Bloqueado: ToolsDo no lee ni toca datos reales de investigación (ver CLAUDE.md)." >&2
  exit 2
fi
exit 0
