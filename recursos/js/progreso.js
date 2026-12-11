/*
 * progreso.js: seguimiento personal de ToolsDo, solo en el navegador.
 *
 * Todo el estado vive en una clave de localStorage, «toolsdo:v1». Las webs de
 * me1catrr.github.io comparten origen, de ahí el prefijo. Nada sale del equipo: para
 * llevarlo a otro ordenador se exporta un JSON a iCloud (Claude/ToolsDo/progreso/) y se
 * importa allí. Safari puede borrar el almacenamiento de una web que no visitas en 7
 * días, así que la exportación semanal es la copia real.
 *
 * Estado: { version: 1,
 *           sesiones: { "A01.1": { estudiado, practicado, verificado: "AAAA-MM-DD" | null,
 *                                   nota: "", visto: "AAAA-MM-DD" } },
 *           dominadas: ["A01", …],          unidades que ya dominas
 *           ultima: "A01.1" | null }         última sesión tocada
 *
 * La lógica (funciones puras) está arriba y se prueba con node --test
 * (pruebas/progreso.test.mjs); el cableado con la página va abajo.
 * Este script se inserta en línea en cada página (scripts/progreso.lua).
 */
(function () {
  "use strict";
  const CLAVE = "toolsdo:v1";
  const ESTADOS = ["estudiado", "practicado", "verificado"];

  // ---------------------------------------------------------------- lógica pura
  function hoy(d) {
    d = d || new Date();
    const p = (n) => String(n).padStart(2, "0");
    return d.getFullYear() + "-" + p(d.getMonth() + 1) + "-" + p(d.getDate());
  }

  function vacio() { return { version: 1, sesiones: {}, dominadas: [], ultima: null }; }

  const esFecha = (v) => typeof v === "string" && /^\d{4}-\d{2}-\d{2}$/.test(v);

  // Acepta cualquier cosa y devuelve un estado válido (descarta lo que no entiende).
  function normaliza(x) {
    const e = vacio();
    if (!x || typeof x !== "object" || x.version !== 1) return e;
    if (x.sesiones && typeof x.sesiones === "object") {
      for (const [id, s] of Object.entries(x.sesiones)) {
        if (!/^[A-Z]\d{2}\.\d+$/.test(id) || !s || typeof s !== "object") continue;
        const r = { nota: typeof s.nota === "string" ? s.nota.slice(0, 2000) : "",
                    visto: esFecha(s.visto) ? s.visto : null };
        for (const k of ESTADOS) r[k] = esFecha(s[k]) ? s[k] : null;
        e.sesiones[id] = r;
      }
    }
    if (Array.isArray(x.dominadas)) {
      e.dominadas = [...new Set(x.dominadas.filter((u) => /^[A-Z]\d{2}$/.test(u)))].sort();
    }
    if (typeof x.ultima === "string" && e.sesiones[x.ultima]) e.ultima = x.ultima;
    return e;
  }

  function marca(estado, id, campo, valor, fecha) {
    const e = normaliza(estado);
    const s = e.sesiones[id] || { estudiado: null, practicado: null, verificado: null, nota: "", visto: null };
    if (ESTADOS.includes(campo)) s[campo] = valor ? (fecha || hoy()) : null;
    else if (campo === "nota") s.nota = String(valor || "").slice(0, 2000);
    else throw new Error("Campo desconocido: " + campo);
    s.visto = fecha || hoy();
    e.sesiones[id] = s;
    e.ultima = id;
    return e;
  }

  function dominar(estado, unidad, si) {
    const e = normaliza(estado);
    const d = new Set(e.dominadas);
    if (si) d.add(unidad); else d.delete(unidad);
    e.dominadas = [...d].filter((u) => /^[A-Z]\d{2}$/.test(u)).sort();
    return e;
  }

  // Importar no borra nada: une los dos estados. En cada fecha gana la más antigua
  // (cuándo se consiguió por primera vez); las notas distintas se conservan las dos.
  function fusiona(a, b) {
    const x = normaliza(a), y = normaliza(b), r = normaliza(a);
    for (const [id, s] of Object.entries(y.sesiones)) {
      const t = x.sesiones[id];
      if (!t) { r.sesiones[id] = s; continue; }
      const m = { nota: t.nota === s.nota || !s.nota ? t.nota : (t.nota ? t.nota + "\n" + s.nota : s.nota) };
      for (const k of ESTADOS) m[k] = [t[k], s[k]].filter(Boolean).sort()[0] || null;
      m.visto = [t.visto, s.visto].filter(Boolean).sort().pop() || null;
      r.sesiones[id] = m;
    }
    r.dominadas = [...new Set([...x.dominadas, ...y.dominadas])].sort();
    const vx = x.ultima && x.sesiones[x.ultima].visto, vy = y.ultima && y.sesiones[y.ultima].visto;
    r.ultima = (vy && (!vx || vy > vx)) ? y.ultima : x.ultima;
    return r;
  }

  function restaDias(f, n) {
    const [a, m, d] = f.split("-").map(Number);
    return hoy(new Date(a, m - 1, d - n));
  }

  function resumen(estado, fechaHoy) {
    const e = normaliza(estado);
    const h = fechaHoy || hoy(), desde = restaDias(h, 6);
    const r = { estudiadas: 0, practicadas: 0, verificadas: 0, semana: 0, dominadas: e.dominadas.length };
    for (const s of Object.values(e.sesiones)) {
      if (s.estudiado) r.estudiadas++;
      if (s.practicado) r.practicadas++;
      if (s.verificado) r.verificadas++;
      if (s.visto && s.visto >= desde && s.visto <= h) r.semana++;
    }
    return r;
  }

  // Siguiente sesión: retoma la última si no está verificada; si lo está, sigue con la
  // misma unidad (aunque sea la tercera sesión seguida de la misma herramienta); si no
  // queda nada en esa unidad, la primera pendiente de una unidad que no domines.
  function siguiente(estado, unidades) {
    const e = normaliza(estado);
    const todas = [];
    for (const u of unidades || []) for (const s of u.sesiones || []) todas.push({ ...s, unidad: u.id });
    const hecha = (id) => Boolean(e.sesiones[id] && e.sesiones[id].verificado);
    if (e.ultima) {
      const actual = todas.find((s) => s.id === e.ultima);
      if (actual && !hecha(actual.id)) return { ...actual, motivo: "retomar" };
      if (actual) {
        const misma = todas.find((s) => s.unidad === actual.unidad && !hecha(s.id));
        if (misma) return { ...misma, motivo: "continuar" };
      }
    }
    const nueva = todas.find((s) => !hecha(s.id) && !e.dominadas.includes(s.unidad));
    return nueva ? { ...nueva, motivo: "nueva" } : null;
  }

  // Nivel alcanzado en una sesión: 0 nada, 1 estudiada, 2 practicada, 3 verificada.
  function nivel(s) {
    if (!s) return 0;
    return s.verificado ? 3 : s.practicado ? 2 : s.estudiado ? 1 : 0;
  }

  // Actividad de los últimos «dias» días (hoy incluido): cuántos registros hay cada día.
  // Cuenta cada fecha de estudiado, practicado o verificado, y el último día visto.
  function actividad(estado, fechaHoy, dias) {
    const e = normaliza(estado);
    const h = fechaHoy || hoy(), n = dias || 28;
    const cuenta = {};
    for (const s of Object.values(e.sesiones)) {
      const fechas = new Set([...ESTADOS.map((k) => s[k]), s.visto].filter(Boolean));
      for (const f of fechas) cuenta[f] = (cuenta[f] || 0) + 1;
    }
    const r = [];
    for (let i = n - 1; i >= 0; i--) { const f = restaDias(h, i); r.push({ fecha: f, n: cuenta[f] || 0 }); }
    return r;
  }

  // Días seguidos con actividad, contando hacia atrás desde hoy (o desde ayer si hoy aún no).
  function racha(estado, fechaHoy) {
    const dias = actividad(estado, fechaHoy, 366);
    let i = dias.length - 1;
    if (dias[i].n === 0) i--;
    let r = 0;
    for (; i >= 0 && dias[i].n > 0; i--) r++;
    return r;
  }

  const api = { CLAVE, hoy, vacio, normaliza, marca, dominar, fusiona, resumen, siguiente, nivel, actividad, racha };
  globalThis.ToolsDoProgreso = api;
  if (typeof document === "undefined") return;

  // ---------------------------------------------------------------- página
  let disponible = true;
  function lee() {
    try { return normaliza(JSON.parse(localStorage.getItem(CLAVE) || "null")); }
    catch (err) { disponible = false; return vacio(); }
  }
  function guarda(e) {
    try { localStorage.setItem(CLAVE, JSON.stringify(e)); return true; }
    catch (err) { disponible = false; return false; }
  }
  function datos() {
    const n = document.getElementById("toolsdo-datos");
    try { return n ? JSON.parse(n.textContent) : null; } catch (err) { return null; }
  }
  const $ = (sel, raiz) => (raiz || document).querySelector(sel);
  function texto(el, t) { if (el) el.textContent = t; }

  // Registro dentro de una microsesión.
  document.querySelectorAll("fieldset.td-registro").forEach((fs) => {
    const id = fs.dataset.sesion;
    const aviso = $(".td-guardado", fs);
    const pinta = () => {
      const s = lee().sesiones[id] || {};
      fs.querySelectorAll("input[data-estado]").forEach((c) => {
        c.checked = Boolean(s[c.dataset.estado]);
        c.title = s[c.dataset.estado] ? "Desde " + s[c.dataset.estado] : "";
      });
      const n = $("textarea[data-nota]", fs); if (n && document.activeElement !== n) n.value = s.nota || "";
    };
    const pintaNivel = () => { fs.dataset.nivel = nivel(lee().sesiones[id]); };
    pinta(); pintaNivel();
    fs.addEventListener("change", pintaNivel);
    fs.addEventListener("change", (ev) => {
      const t = ev.target;
      let e = lee();
      if (t.dataset.estado) e = marca(e, id, t.dataset.estado, t.checked);
      else if (t.hasAttribute("data-nota")) e = marca(e, id, "nota", t.value);
      else return;
      const ok = guarda(e);
      texto(aviso, ok ? "Guardado en este navegador" : "No se pudo guardar: el navegador no permite almacenamiento local.");
      if (aviso) {
        aviso.classList.remove("td-visible"); void aviso.offsetWidth; aviso.classList.add("td-visible");
        aviso.classList.toggle("td-error", !ok);
      }
      pinta();
    });
  });

  // Estado de cada enlace a una sesión (portada, mapa, catálogo): data-nivel 0–3.
  const nombresNivel = ["pendiente", "estudiada", "practicada", "verificada"];
  function decora() {
    const e = lee();
    document.querySelectorAll("a[data-sesion]").forEach((a) => {
      const n = nivel(e.sesiones[a.dataset.sesion]);
      a.dataset.nivel = n;
      const sr = a.querySelector(".td-sr") || a.appendChild(Object.assign(document.createElement("span"), { className: "visually-hidden td-sr" }));
      sr.textContent = " (" + nombresNivel[n] + ")";
    });
    // Progreso de la etapa en la portada: verificadas sobre sesiones desarrolladas.
    const barraEtapa = document.getElementById("td-etapa-progreso");
    const d0 = datos();
    if (barraEtapa && d0) {
      const ids = d0.unidades.flatMap((u) => (u.sesiones || []).map((s) => s.id));
      const hechas = ids.filter((id) => nivel(e.sesiones[id]) === 3).length;
      const tocadas = ids.filter((id) => nivel(e.sesiones[id]) > 0).length;
      barraEtapa.style.setProperty("--hecho", ids.length ? hechas / ids.length : 0);
      barraEtapa.style.setProperty("--tocado", ids.length ? tocadas / ids.length : 0);
      texto(document.getElementById("td-etapa-cifra"), hechas + " de " + ids.length + " verificadas");
      // Cifra de cada pestaña de semana: verificadas de esa semana.
      document.querySelectorAll("[data-semana-cifra]").forEach((el) => {
        const sem = d0.unidades.flatMap((u) => (u.sesiones || []).filter((x) => String(x.semana || 1) === el.dataset.semanaCifra));
        texto(el, sem.filter((x) => nivel(e.sesiones[x.id]) === 3).length + "/" + sem.length);
      });
    }
  }
  decora();
  window.addEventListener("storage", decora);

  // Portada: continuar aprendiendo y resolver una necesidad.
  const cont = document.getElementById("td-continuar");
  const d = datos();
  if (cont && d) {
    const s = siguiente(lee(), d.unidades);
    const enlace = $("a", cont), detalle = $(".td-detalle", cont);
    if (s) {
      enlace.href = d.raiz + s.href.replace(/\.qmd$/, ".html");
      const t = $(".td-continuar-tit", cont), i = $(".td-continuar-id", cont);
      if (t) { texto(t, s.titulo); texto(i, s.id); } else texto(enlace, s.id + " · " + s.titulo);
      const b = $(".td-continuar-boton span", cont);
      if (b) texto(b, s.motivo === "retomar" ? "Retomar" : "Empezar");
      texto(detalle, { retomar: "La dejaste a medias.", continuar: "Sigues con la misma herramienta.", nueva: "Siguiente sesión pendiente." }[s.motivo]);
    }
  }
  // Pestañas de semanas de la portada: abre la de la siguiente sesión; flechas para moverse.
  const tabs = Array.from(document.querySelectorAll(".td-semana-tabs [role=tab]"));
  if (tabs.length) {
    const abre = (tab, foco) => {
      tabs.forEach((t) => {
        const activa = t === tab;
        t.setAttribute("aria-selected", activa);
        t.tabIndex = activa ? 0 : -1;
        const panel = document.getElementById(t.getAttribute("aria-controls"));
        if (panel) panel.hidden = !activa;
      });
      if (foco) tab.focus();
    };
    tabs.forEach((t, i) => {
      t.addEventListener("click", () => abre(t));
      t.addEventListener("keydown", (ev) => {
        const paso = { ArrowRight: 1, ArrowLeft: -1 }[ev.key];
        if (paso) { ev.preventDefault(); abre(tabs[(i + paso + tabs.length) % tabs.length], true); }
      });
    });
    const sig = d && siguiente(lee(), d.unidades);
    const item = sig && document.querySelector('.td-etapa a[data-sesion="' + sig.id + '"]');
    const panel = item && item.closest("[data-semana]");
    const tab = panel && tabs.find((t) => t.dataset.semana === panel.dataset.semana);
    if (tab) abre(tab);
  }
  const form = document.getElementById("td-necesidad-form");
  if (form) form.addEventListener("submit", (ev) => {
    ev.preventDefault();
    const q = $("input", form).value.trim();
    location.href = form.getAttribute("action") + (q ? "?necesidad=" + encodeURIComponent(q) : "");
  });

  // Catálogo: filtro en vivo, también desde ?necesidad= de la portada (no ?q=, que Quarto reserva para su buscador).
  const filtro = document.getElementById("td-filtro");
  if (filtro) {
    const sin = document.getElementById("td-sin-resultados");
    const norma = (t) => t.toLowerCase().normalize("NFD").replace(/[̀-ͯ]/g, "");
    const aplica = () => {
      const palabras = norma(filtro.value).split(/\s+/).filter(Boolean);
      let n = 0;
      document.querySelectorAll(".td-catalogo tbody tr").forEach((tr) => {
        const ok = palabras.every((p) => norma(tr.textContent).includes(p));
        tr.hidden = !ok; if (ok) n++;
      });
      if (sin) sin.hidden = n > 0;
      const total = document.querySelectorAll(".td-catalogo tbody tr").length;
      texto(document.getElementById("td-cuenta"), palabras.length ? n + " de " + total : total + " herramientas");
    };
    filtro.value = new URLSearchParams(location.search).get("necesidad") || "";
    filtro.addEventListener("input", aplica);
    aplica();
  }

  // Mi aprendizaje: resumen, unidades dominadas, exportar e importar.
  const panel = document.getElementById("td-aprendizaje");
  if (panel) {
    const pinta = () => {
      const e = lee(), r = resumen(e);
      texto($("#td-semana"), r.semana);
      texto($("#td-estudiadas"), r.estudiadas);
      texto($("#td-verificadas"), r.verificadas);
      texto($("#td-dominadas"), r.dominadas);
      texto($("#td-racha"), racha(e));
      // Anillo de la etapa: sesiones desarrolladas verificadas.
      const anillo = $("#td-anillo");
      if (anillo && d) {
        const ids = d.unidades.flatMap((u) => (u.sesiones || []).map((s) => s.id));
        const hechas = ids.filter((id) => nivel(e.sesiones[id]) === 3).length;
        const valor = $(".td-anillo-valor", anillo);
        if (valor) {
          valor.style.strokeDasharray = (ids.length ? (100 * hechas) / ids.length : 0) + " 100";
          valor.style.opacity = hechas ? 1 : 0;      // sin progreso, sin el punto del extremo redondeado
        }
        anillo.setAttribute("aria-label", hechas + " de " + ids.length + " sesiones de la etapa verificadas");
        texto($("#td-anillo-cifra"), hechas + "/" + ids.length);
      }
      // Actividad de las cuatro últimas semanas.
      const mapaDias = $("#td-actividad");
      if (mapaDias) {
        mapaDias.replaceChildren();
        for (const dia of actividad(e, null, 28)) {
          const c = document.createElement("span");
          c.className = "td-dia";
          c.dataset.n = Math.min(dia.n, 3);
          const [a, m, dd] = dia.fecha.split("-");
          c.title = dd + "/" + m + "/" + a + ": " + (dia.n ? dia.n + " registro" + (dia.n > 1 ? "s" : "") : "sin actividad");
          mapaDias.append(c);
        }
      }
      // Sesiones registradas, con sus tres estados.
      const lista = $("#td-lista");
      if (lista) {
        lista.replaceChildren();
        const ids = Object.keys(e.sesiones).sort();
        if (!ids.length) {
          const li = document.createElement("li"); li.className = "td-vacio";
          li.textContent = "Todavía no has registrado ninguna sesión. Empieza por la primera de la etapa.";
          lista.append(li);
        }
        const titulos = {}, rutas = {};
        if (d) for (const u of d.unidades) for (const s of u.sesiones || []) { titulos[s.id] = s.titulo; rutas[s.id] = d.raiz + s.href.replace(/\.qmd$/, ".html"); }
        for (const id of ids) {
          const s = e.sesiones[id], li = document.createElement("li");
          const cab = document.createElement(rutas[id] ? "a" : "span");
          if (rutas[id]) cab.href = rutas[id];
          cab.className = "td-reg-tit";
          cab.innerHTML = "<code></code><span></span>";
          cab.firstChild.textContent = id; cab.lastChild.textContent = titulos[id] || "";
          const pips = document.createElement("span");
          pips.className = "td-pips";
          for (const [k, t] of [["estudiado", "Estudiada"], ["practicado", "Practicada"], ["verificado", "Verificada"]]) {
            const p = document.createElement("span");
            p.className = "td-pip" + (s[k] ? " td-pip-si" : "");
            p.textContent = t; p.title = s[k] ? t + " el " + s[k].split("-").reverse().join("/") : t + ": pendiente";
            pips.append(p);
          }
          li.append(cab, pips);
          if (s.nota) { const n = document.createElement("p"); n.className = "td-reg-nota"; n.textContent = s.nota; li.append(n); }
          lista.append(li);
        }
      }
      const dom = $("#td-dominio");
      if (dom && d) {
        dom.replaceChildren();
        for (const u of d.unidades) {
          const l = document.createElement("label"), c = document.createElement("input");
          c.type = "checkbox"; c.checked = e.dominadas.includes(u.id); c.dataset.unidad = u.id;
          const id = document.createElement("code"); id.textContent = u.id;
          l.className = "td-dom";
          l.append(c, id, " " + u.titulo); dom.append(l);
        }
      }
      if (!disponible) texto($("#td-aviso"), "Este navegador no permite guardar datos locales: el progreso no se conservará.");
    };
    pinta();
    panel.addEventListener("change", (ev) => {
      const t = ev.target;
      if (t.dataset && t.dataset.unidad) { guarda(dominar(lee(), t.dataset.unidad, t.checked)); pinta(); }
    });
    const exp = $("#td-exportar");
    if (exp) exp.addEventListener("click", () => {
      const blob = new Blob([JSON.stringify(lee(), null, 2)], { type: "application/json" });
      const a = document.createElement("a");
      a.href = URL.createObjectURL(blob); a.download = "toolsdo-progreso-" + hoy() + ".json";
      document.body.append(a); a.click(); a.remove();
      setTimeout(() => URL.revokeObjectURL(a.href), 1000);
      texto($("#td-aviso"), "Exportado. Guárdalo en iCloud Drive › Claude › ToolsDo › progreso.");
    });
    const imp = $("#td-importar");
    if (imp) imp.addEventListener("change", async () => {
      const f = imp.files && imp.files[0];
      if (!f) return;
      try {
        const ajeno = JSON.parse(await f.text());
        if (!ajeno || ajeno.version !== 1) throw new Error("no es un progreso de ToolsDo");
        guarda(fusiona(lee(), ajeno));
        texto($("#td-aviso"), "Importado y unido al progreso de este navegador. No se ha borrado nada.");
      } catch (err) {
        texto($("#td-aviso"), "No se pudo importar: " + err.message + ".");
      }
      imp.value = ""; pinta();
    });
  }
})();
