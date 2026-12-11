# ToolsDo · instrucciones para Claude Code

ToolsDo es la web de autoformación de Rafael Castro Triguero (GitHub `me1catrr`) en
herramientas digitales transversales: *Learn · Practice · Integrate*, 30 minutos al día.
Forma colección con ClaudeDo (trabajo con IA) y JuliaDo (programación científica), con la
misma estética y metodología y sin duplicar contenidos.

**Lo primero es el aprendizaje personal, no la cantidad de páginas.**

## Normas permanentes
- Sencillez y claridad antes que complejidad técnica. Mínimas dependencias.
- Trabajo secuencial y supervisado. No abrir varias sesiones de agentes sin autorización.
- Nada destructivo: no borrar, sobrescribir ni reescribir historial.
- Ni commits, ni pushes, ni publicación sin autorización explícita, cada vez.
- No modificar otros repositorios (ClaudeDo, JuliaDo, OpenNeuroMIND…) ni `Claude/_sistema`
  sin permiso; los cambios en ficheros compartidos se enseñan antes como diff.
- No instalar ni actualizar herramientas globales sin consultar.
- Datos: solo sintéticos o públicos. No acceder a datos reales de investigación ni de
  participantes. Nunca credenciales, tokens ni secretos en el repo ni en las copias.
- Verificar antes de dar algo por terminado y distinguir siempre lo **documentado**,
  **simulado**, **ejecutado** y **revisado** (campo `evidencia` de cada microsesión).
- Una sola ficha de continuidad (`_continuidad.md`). No crear más documentos de planificación.

## Estructura
- `_temario.yml`: mapa de conocimientos (bloques A–E y L, unidades, sesiones). Es
  orientativo: una unidad se desarrolla solo cuando hace falta. Los identificadores (`A01`,
  `A01.1`) son estables. Cada sesión lleva `semana:` (de la etapa en curso) y la portada la
  agrupa en pestañas; los títulos de las semanas están en `temario.semanas`.
- `_catalogo.yml`: necesidad → herramienta. Crece con cada sesión.
- Microsesión = una página con cabecera `microsesion:` y cinco pasos visibles
  (`::: {.paso tipo="comprender|practicar|aplicar|comprobar|registrar"}`). Molde:
  `plantilla/microsesion.qmd`. Formato en `scripts/microsesion.lua`.
- Progreso: solo en el navegador (`recursos/js/progreso.js`, clave `toolsdo:v1`), con
  exportación e importación JSON hacia `iCloud Drive/Claude/ToolsDo/progreso/`.
- Las órdenes van en cajas de terminal y **nunca se ejecutan al renderizar**
  (`execute: enabled: false`): `::: {.orden data-titulo="Ejecutar · subtítulo"}`, con las
  tres modalidades de OpenNeuroMIND (Ejecutar, Revisar, Diagnóstico), que da forma
  `scripts/orden.lua`. Las salidas esperadas van en bloques `{.salida}` (o `{.diff .salida}`).
  Cuando el componente original de OpenNeuroMIND esté en este equipo, se compara y se
  unifica el marcado: no mantener dos.
- Diseño: un solo sistema visual en `styles.css` (variables en `:root`; el modo oscuro solo
  cambia variables), temas `marca.scss` / `marca-oscuro.scss`, iconos propios en
  `recursos/iconos.svg` y detalles de interfaz en `recursos/js/interfaz.js`. Tipografía del
  sistema, sin fuentes ni servicios externos. Cuidar el diseño es parte del objetivo:
  ToolsDo es el referente estético de los proyectos futuros. Mejor pocas sesiones
  impecables que muchas apresuradas.
- Ámbito: aquí los fundamentos de cada herramienta. Su uso con Claude (por ejemplo,
  worktrees para agentes) va en ClaudeDo; Julia dentro de Quarto, en JuliaDo.

## Trabajo en varios equipos
GitHub (repo público, web en me1catrr.github.io/toolsdo, publicada por `.github/workflows/pruebas.yml` al subir a main) es la fuente oficial; cada Mac tiene su clon en `~/Proyectos/toolsdo` (rutas con
`$HOME`, nunca absolutas). Un equipo a la vez.
- **Al empezar.** El hook `SessionStart` hace `git fetch` e informa. Si la copia va por detrás
  o hay cambios sin commit, avisa antes de editar. Lee `_continuidad.md` (enlace a
  `iCloud Drive/Claude/ToolsDo/CONTINUIDAD.md`) y resume su bandeja si tiene entradas.
- **Al cerrar.** Actualiza `_continuidad.md` (hecho y siguiente tarea), propón el commit y
  recuerda el push y la exportación del progreso antes de cambiar de equipo.
- **Copia semanal.** `scripts/copia.sh` (git bundle verificado + SHA-256 en
  `Claude/ToolsDo/copias/`). Solo copia los no versionados listados en `.copia-incluir`.

## Comprobaciones
```bash
quarto render          # sin avisos de los filtros
node --test pruebas/*.test.mjs   # lógica de progreso
```
