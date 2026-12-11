#!/usr/bin/env bash
# Copiado de ClaudeDo (.claude/hooks/comprobar-sincronizacion.sh, commit 0f2d927, MIT).
# SessionStart: comprueba, al abrir o reanudar una sesión, si esta copia está al día con GitHub.
# Lo que se imprime por stdout entra en el contexto de Claude al empezar (ver CLAUDE.md,
# «Trabajo en varios equipos»). No modifica nada: solo `git fetch` y lecturas.
cd "${CLAUDE_PROJECT_DIR:-.}" 2>/dev/null || exit 0
git rev-parse --is-inside-work-tree >/dev/null 2>&1 || exit 0

equipo=$(scutil --get ComputerName 2>/dev/null || hostname -s)
rama=$(git rev-parse --abbrev-ref HEAD 2>/dev/null)

# Rama sin remoto (p. ej. una rama solo local): no hay nada con lo que comparar.
if ! git rev-parse --abbrev-ref '@{u}' >/dev/null 2>&1; then
  cambios=$(git status --porcelain 2>/dev/null | wc -l | tr -d ' ')
  echo "Sincronización [$equipo, $rama]: esta rama no tiene remoto; existe solo en este equipo y no se sincroniza con GitHub ni con los otros Mac ($cambios fichero(s) sin commit)."
  exit 0
fi

if ! GIT_TERMINAL_PROMPT=0 git fetch --quiet origin 2>/dev/null; then
  echo "Sincronización [$equipo]: no se pudo contactar con GitHub (¿sin red?). La copia local puede estar desactualizada: avisa al usuario antes de editar."
  exit 0
fi

detras=$(git rev-list --count HEAD..@{u} 2>/dev/null || echo 0)
delante=$(git rev-list --count @{u}..HEAD 2>/dev/null || echo 0)
cambios=$(git status --porcelain 2>/dev/null | wc -l | tr -d ' ')

avisos=()
[ "$detras" -gt 0 ] && avisos+=("va $detras commit(s) POR DETRÁS de GitHub: probablemente se trabajó en otro equipo. Antes de editar, avisa al usuario y propón \`git pull --ff-only\`")
[ "$delante" -gt 0 ] && avisos+=("tiene $delante commit(s) sin subir: recuérdale al usuario el push pendiente")
[ "$cambios" -gt 0 ] && avisos+=("tiene $cambios fichero(s) con cambios sin commit de una sesión anterior")

if [ ${#avisos[@]} -eq 0 ]; then
  echo "Sincronización [$equipo, $rama]: al día con GitHub y sin cambios pendientes."
else
  echo "Sincronización [$equipo, $rama]: ATENCIÓN, esta copia:"
  for a in "${avisos[@]}"; do echo "  - $a."; done
fi
exit 0
