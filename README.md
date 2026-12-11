# ToolsDo

**Learn · Practice · Integrate.** Autoformación diaria, en sesiones de 30 minutos, en las
herramientas digitales transversales de la investigación y la docencia: terminal, Git,
Quarto, Typst, visualización web, publicación y metodología reproducible.

Forma parte de una colección personal: ClaudeDo (IA), JuliaDo (Julia) y ToolsDo
(herramientas). Web: <https://me1catrr.github.io/toolsdo/>. Primera etapa: terminal, Warp
y Git, con un proyecto de prácticas sintético (`practicas/crear-practica.sh`).

## Qué hay
- **Mapa de conocimientos** (`_temario.yml`): seis bloques, A Entorno, B Documentación,
  C Visualización, D Publicación, E Metodología y L Laboratorio, más una sección de Actualidad.
  Es un mapa orientativo, no un programa obligatorio.
- **Catálogo de herramientas** (`_catalogo.yml`): qué herramienta usar para cada necesidad.
- **Microsesiones** de cinco pasos: comprender, practicar, aplicar, comprobar y registrar.
- **Mi aprendizaje**: progreso guardado solo en el navegador, con exportación e importación JSON.

## Uso local
```bash
quarto preview         # web en local
node --test pruebas/*.test.mjs   # pruebas
scripts/copia.sh       # copia verificada en iCloud (git bundle + SHA-256)
```

Requisitos: Quarto ≥ 1.10 y Node ≥ 20 (solo para las pruebas). Sin más dependencias.

## Licencias
Código bajo MIT (`LICENSE`); contenidos bajo CC BY-SA 4.0 (`LICENSE-CONTENIDO`).
Los componentes reutilizados de ClaudeDo y OpenNeuroMIND indican su procedencia en el propio fichero.
