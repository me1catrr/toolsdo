/*
 * interfaz.js: detalles de interfaz de ToolsDo (sin dependencias).
 *
 *  - Cajas de terminal: indicador de orden ($) en cada línea que se teclea y botón
 *    «Copiar», que copia solo las órdenes (el indicador es CSS y no se copia).
 *  - Microsesión: la barra de pasos marca el paso en el que estás al desplazarte.
 *
 * Todo es mejora progresiva: sin JavaScript la página se lee y se usa igual.
 * Se inserta en línea en cada página (scripts/incrustar.lua).
 */
(function () {
  "use strict";
  if (typeof document === "undefined") return;
  const raiz = document.documentElement;
  const sinMovimiento = window.matchMedia && matchMedia("(prefers-reduced-motion: reduce)").matches;

  // Altura de la barra superior, para que la barra de pasos se pegue justo debajo.
  const cabecera = document.getElementById("quarto-header");
  const inicio = document.querySelector(".td-inicio");
  const pie = document.querySelector("footer.footer, .nav-footer");
  const mideCabecera = () => {
    raiz.style.setProperty("--td-nav", (cabecera ? cabecera.offsetHeight : 0) + "px");
    // Portada: alto disponible entre su borde superior y el pie, para llenar la ventana.
    if (inicio) {
      const arriba = inicio.getBoundingClientRect().top + window.scrollY;
      const abajo = pie ? pie.offsetHeight : 0;
      raiz.style.setProperty("--td-alto", Math.max(0, window.innerHeight - arriba - abajo) + "px");
    }
  };
  mideCabecera();
  window.addEventListener("resize", mideCabecera, { passive: true });

  // ------------------------------------------------------------ cajas de terminal
  // Marca qué líneas se teclean (llevan $) y cuáles continúan la anterior.
  function marcaLineas(code) {
    const lineas = [...code.children].filter((n) => n.tagName === "SPAN" && n.id);
    let previa = "", heredoc = null, bucle = 0;
    for (const l of lineas) {
      const t = l.textContent;
      const limpio = t.trim();
      let clase = "td-l-orden";
      if (heredoc) {
        clase = "td-l-cont";
        if (limpio === heredoc) heredoc = null;
      } else if (!limpio) {
        clase = "td-l-vacia";
      } else if (limpio.startsWith("#")) {
        clase = "td-l-coment";
      } else if (/(\\|\||&&|\|\|)\s*$/.test(previa) || /^\s/.test(t) || /^(\||&&|\|\||done\b|fi\b|esac\b|\}|\))/.test(limpio) || bucle > 0) {
        clase = "td-l-cont";
      }
      const h = limpio.match(/<<-?\s*['"]?(\w+)['"]?/);
      if (h && !heredoc && clase !== "td-l-coment") heredoc = h[1];
      if (/\b(do|then)\s*$/.test(limpio)) bucle++;
      if (/^(done|fi)\b/.test(limpio)) bucle = Math.max(0, bucle - 1);
      l.classList.add(clase);
      previa = clase === "td-l-coment" ? previa : t;
    }
  }

  const avisoCopia = document.createElement("p");
  avisoCopia.className = "visually-hidden";
  avisoCopia.setAttribute("aria-live", "polite");
  document.body.append(avisoCopia);

  async function copia(texto) {
    try { await navigator.clipboard.writeText(texto); return true; }
    catch (err) {
      const ta = document.createElement("textarea");
      ta.value = texto; ta.setAttribute("readonly", ""); ta.style.position = "fixed"; ta.style.opacity = "0";
      document.body.append(ta); ta.select();
      let ok = false;
      try { ok = document.execCommand("copy"); } catch (e) { ok = false; }
      ta.remove();
      return ok;
    }
  }

  document.querySelectorAll(".orden").forEach((caja) => {
    caja.querySelectorAll("pre code").forEach(marcaLineas);
    const boton = caja.querySelector(".orden-copiar");
    if (!boton) return;
    boton.hidden = false;
    boton.setAttribute("aria-label", "Copiar las órdenes de esta caja");
    const rotulo = boton.querySelector("span");
    boton.addEventListener("click", async () => {
      const texto = [...caja.querySelectorAll("pre code")].map((c) => c.textContent.replace(/\n$/, "")).join("\n");
      const ok = await copia(texto);
      boton.classList.toggle("td-copiado", ok);
      if (rotulo) rotulo.textContent = ok ? "Copiado" : "No se pudo copiar";
      avisoCopia.textContent = ok ? "Órdenes copiadas al portapapeles." : "No se pudieron copiar las órdenes.";
      clearTimeout(boton._t);
      boton._t = setTimeout(() => {
        boton.classList.remove("td-copiado");
        if (rotulo) rotulo.textContent = "Copiar";
      }, 1800);
    });
  });

  // ------------------------------------------------------------ pasos de la sesión
  const barra = document.querySelector(".td-pasos");
  if (barra) {
    const enlaces = [...barra.querySelectorAll("a[data-paso]")];
    const secciones = enlaces.map((a) => document.querySelector(".td-paso-" + a.dataset.paso)).filter(Boolean);
    let pendiente = false;
    const actualiza = () => {
      pendiente = false;
      const nav = parseFloat(getComputedStyle(raiz).getPropertyValue("--td-nav")) || 0;
      const linea = nav + barra.offsetHeight + window.innerHeight * 0.25;
      let actual = -1;
      secciones.forEach((s, i) => { if (s.getBoundingClientRect().top <= linea) actual = i; });
      if (window.innerHeight + window.scrollY >= document.body.scrollHeight - 4) actual = secciones.length - 1;
      enlaces.forEach((a, i) => {
        if (i === actual) a.setAttribute("aria-current", "step"); else a.removeAttribute("aria-current");
        a.classList.toggle("td-pasado", i < actual);
      });
      barra.classList.toggle("td-pegada", barra.getBoundingClientRect().top <= nav + 1 && window.scrollY > 0);
    };
    const programa = () => { if (!pendiente) { pendiente = true; requestAnimationFrame(actualiza); } };
    window.addEventListener("scroll", programa, { passive: true });
    window.addEventListener("resize", programa, { passive: true });
    actualiza();
    // Al saltar a un paso, desplazamiento suave (salvo si se prefiere sin movimiento).
    enlaces.forEach((a) => a.addEventListener("click", (ev) => {
      const s = document.getElementById("paso-" + a.dataset.paso);
      if (!s) return;
      ev.preventDefault();
      s.scrollIntoView({ behavior: sinMovimiento ? "auto" : "smooth", block: "start" });
      history.replaceState(null, "", "#paso-" + a.dataset.paso);
    }));
  }
})();
