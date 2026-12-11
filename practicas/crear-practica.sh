#!/usr/bin/env bash
# crear-practica.sh: crea el proyecto de prácticas «eeg-mini» de la primera etapa
# (terminal, Git y Warp). Todo es sintético: no contiene ni lee datos reales.
#
# Crea, en $TOOLSDO_PRACTICAS (por defecto ~/toolsdo-practicas):
#   eeg-mini/               proyecto con código Julia (solo texto), datos y logs sintéticos,
#                           un guion de procesado y un historial Git realista
#   remoto-eeg-mini.git     repo «bare» que hace de GitHub en las prácticas de sincronización
#
# Ramas que deja preparadas:
#   main                       historial de 6 commits
#   claude/limpieza-logs       una rama «de Claude» que se fusiona sin conflicto
#   claude/ventana-hann        otra que choca con main en la misma línea (conflicto a propósito)
#
# Nunca borra ni sobrescribe: si la carpeta ya existe, se detiene. Para empezar de cero,
# renombra la anterior (mv ~/toolsdo-practicas ~/toolsdo-practicas-vieja) y repite.
#
# Uso:  bash ~/Proyectos/toolsdo/practicas/crear-practica.sh
set -euo pipefail

BASE="${TOOLSDO_PRACTICAS:-$HOME/toolsdo-practicas}"
P="$BASE/eeg-mini"
R="$BASE/remoto-eeg-mini.git"

if [ -e "$P" ] || [ -e "$R" ]; then
  echo "✗ Ya existe $P o $R: no toco nada." >&2
  echo "  Para empezar de cero: mv \"$BASE\" \"$BASE-vieja\" y vuelve a ejecutar este guion." >&2
  exit 1
fi

mkdir -p "$P"/{src,datos/sintetico,logs,scripts,resultados}
cd "$P"

# Commits con autor y fecha fijos: el historial es idéntico en todos los ordenadores.
commit() {  # commit "AAAA-MM-DD HH:MM" "autor" "mensaje"
  local fecha="$1T$2:00+01:00" autor="$3" msg="$4" correo="practicas@toolsdo.invalid"
  [ "$autor" = "Claude (simulado)" ] && correo="claude@toolsdo.invalid"
  git add -A
  GIT_AUTHOR_DATE="$fecha" GIT_COMMITTER_DATE="$fecha" \
    git -c user.name="$autor" -c user.email="$correo" commit -q -m "$msg"
}

git init -q -b main
git config user.name "Practicas ToolsDo"
git config user.email "practicas@toolsdo.invalid"

# ------------------------------------------------------------------ commit 1
cat > README.md <<'EOF'
# eeg-mini

Proyecto de prácticas de ToolsDo: una cadena de procesado EEG en miniatura.
Todos los datos son sintéticos (senoides con ruido determinista). No hay registros reales.

- `src/`      funciones (Julia, solo para leer y buscar; no hace falta ejecutarlas)
- `datos/`    cinco sujetos sintéticos, S01–S05
- `logs/`     registro de una ejecución del procesado
- `scripts/`  `procesar.sh`, el guion que se lanza desde la terminal
EOF
cat > src/filtros.jl <<'EOF'
"""Filtro paso banda de los canales EEG (Butterworth, fase cero)."""
function filtro_banda(x, fs; f_baja = 1.0, f_alta = 40.0, orden = 4)
    # Diseño del filtro y aplicación hacia delante y hacia atrás (filtfilt).
    return filtfilt(butter_banda(f_baja, f_alta, fs, orden), x)
end
EOF
cat > src/ica.jl <<'EOF'
"""Separación de fuentes por ICA (FastICA) y rechazo de componentes oculares."""
function ica_fastica(X; n_componentes = 4, max_iter = 200, tol = 1e-4)
    W = inicializa_pesos(n_componentes, size(X, 1))
    for it in 1:max_iter
        W_nuevo = paso_fastica(W, X)
        convergencia(W, W_nuevo) < tol && return W_nuevo
        W = W_nuevo
    end
    @warn "FastICA no ha convergido en $max_iter iteraciones"
    return W
end

function componentes_oculares(W, X; umbral = 0.8)
    # Marca como ocular una componente muy correlada con los canales frontales.
    return findall(c -> correlacion_frontal(c, X) > umbral, eachrow(W * X))
end
EOF
commit 2026-12-01 09:10 "Practicas ToolsDo" "Estructura inicial: filtros e ICA"

# ------------------------------------------------------------------ commit 2: datos
for s in 1 2 3 4 5; do
  awk -v s="$s" 'BEGIN {
    print "tiempo,Fz,Cz,Pz,Oz";
    for (i = 0; i < 250; i++) {
      t = i / 250;
      r = ((i * 7919 + s * 104729) % 1000) / 1000 - 0.5;           # ruido determinista
      printf "%.3f,%.2f,%.2f,%.2f,%.2f\n", t,
        10*sin(2*3.14159*10*t) + 3*r + (s==3 ? 40*(i%50==0) : 0),  # S03: picos de parpadeo
        8*sin(2*3.14159*10*t + 0.3) + 2*r,
        12*sin(2*3.14159*9*t) + 2*r,
        15*sin(2*3.14159*10*t + 1) + (s==5 ? 25 : 0) + r            # S05: canal Oz desplazado
    }
  }' > "datos/sintetico/sujeto-S0$s.csv"
done
commit 2026-12-02 10:00 "Practicas ToolsDo" "Datos sintéticos de cinco sujetos"

# ------------------------------------------------------------------ commit 3: espectro y guion
cat > src/espectro.jl <<'EOF'
"""Densidad espectral de potencia por el método de Welch."""
function psd_welch(x, fs; ventana = :hamming, solape = 0.5, n_segmento = 256)
    return welch_pgram(x, n_segmento, solape; fs = fs, window = ventana)
end

"""Potencia relativa en la banda alfa (8–13 Hz)."""
potencia_alfa(f, P) = sum(P[(f .>= 8) .& (f .<= 13)]) / sum(P)
EOF
cat > scripts/procesar.sh <<'EOF'
#!/usr/bin/env bash
# procesar.sh: simula la cadena de procesado de un sujeto (sin cálculo real).
#   bash scripts/procesar.sh S01          procesa un sujeto
#   bash scripts/procesar.sh S01 --lento  igual, pero tarda unos dos minutos (para practicar procesos)
# Códigos de salida: 0 bien · 1 uso incorrecto · 2 faltan datos · 3 canal sospechoso
sujeto="${1:-}"
if [ -z "$sujeto" ]; then
  echo "Uso: bash scripts/procesar.sh S01 [--lento]" >&2
  exit 1
fi
fichero="datos/sintetico/sujeto-$sujeto.csv"
if [ ! -f "$fichero" ]; then
  echo "ERROR: no existe $fichero" >&2
  exit 2
fi
pasos=(carga filtrado ica espectro informe)
for paso in "${pasos[@]}"; do
  echo "[$sujeto] $paso… hecho"
  [ "${2:-}" = "--lento" ] && sleep 24
done
filas=$(($(wc -l < "$fichero") - 1))
media_oz=$(awk -F, 'NR > 1 { s += $5 } END { m = s / (NR - 1); if (m > -0.05 && m < 0.05) m = 0; printf "%.1f", m }' "$fichero")
echo "[$sujeto] $filas muestras · media de Oz = $media_oz µV"
mkdir -p resultados
echo "$sujeto,$filas,$media_oz" >> resultados/resumen.csv
if awk -v m="$media_oz" 'BEGIN { exit !(m > 10 || m < -10) }'; then
  echo "AVISO: la media de Oz de $sujeto es anómala ($media_oz µV): revisa el canal" >&2
  exit 3
fi
exit 0
EOF
chmod +x scripts/procesar.sh
printf 'resultados/\n.DS_Store\n' > .gitignore
commit 2026-12-03 11:30 "Practicas ToolsDo" "Espectro de Welch y guion de procesado"

# ------------------------------------------------------------------ commit 4: log
awk 'BEGIN {
  split("Fz Cz Pz Oz", ch, " ");
  for (i = 0; i < 120; i++) {
    s = sprintf("S0%d", i % 5 + 1); c = ch[int(i / 5) % 4 + 1];
    h = 9 + int(i / 60); m = i % 60;
    if (s == "S03" && (c == "Fz" || c == "Cz"))      { lv = "WARN";  msg = "componente ocular en " c " rechazada" }
    else if (s == "S05" && c == "Oz")                 { lv = "ERROR"; msg = "canal " c " con deriva: se excluye" }
    else if (i % 17 == 0)                             { lv = "WARN";  msg = "FastICA no ha convergido en 200 iteraciones" }
    else                                              { lv = "INFO";  msg = "canal " c " procesado" }
    printf "2026-12-04 %02d:%02d:%02d %-5s [%s] %s\n", h, m, (i * 13) % 60, lv, s, msg
  }
}' > logs/pipeline-2026-12-04.log
commit 2026-12-04 12:15 "Practicas ToolsDo" "Log de la ejecución del 4 de diciembre"

# ------------------------------------------------------------------ rama claude/limpieza-logs
git switch -q -c claude/limpieza-logs
cat >> README.md <<'EOF'

## Logs
Cada ejecución deja un fichero `logs/pipeline-AAAA-MM-DD.log` con una línea por canal:
fecha, hora, nivel (INFO, WARN, ERROR), sujeto y mensaje.
EOF
commit 2026-12-05 16:40 "Claude (simulado)" "Documenta el formato de los logs"

# ------------------------------------------------------------------ rama claude/ventana-hann
git switch -q main
git switch -q -c claude/ventana-hann
sed -i.bak 's/ventana = :hamming/ventana = :hann/' src/espectro.jl && rm src/espectro.jl.bak
commit 2026-12-05 17:05 "Claude (simulado)" "Usa ventana de Hann en el espectro de Welch"

# ------------------------------------------------------------------ main sigue avanzando
git switch -q main
sed -i.bak 's/solape = 0.5/solape = 0.75/; s/ventana = :hamming/ventana = :blackman/' src/espectro.jl && rm src/espectro.jl.bak
commit 2026-12-06 09:20 "Practicas ToolsDo" "Ventana Blackman y solape del 75 % en Welch"
sed -i.bak 's/f_alta = 40.0/f_alta = 45.0/' src/filtros.jl && rm src/filtros.jl.bak
commit 2026-12-07 10:05 "Practicas ToolsDo" "Sube a 45 Hz el corte superior del filtro"

# ------------------------------------------------------------------ remoto que hace de GitHub
git init -q --bare -b main "$R"
git remote add origin "$R"
git push -q origin main
git branch -q --set-upstream-to=origin/main main

echo "✓ Proyecto de prácticas creado en $P"
echo "  Remoto simulado (hace de GitHub): $R"
echo "  Siguiente paso: cd \"$P\""
