// Pruebas de la lógica de progreso (recursos/js/progreso.js). Sin dependencias:
//   node --test pruebas/
import { test } from "node:test";
import assert from "node:assert/strict";
import { readFileSync } from "node:fs";

const codigo = readFileSync(new URL("../recursos/js/progreso.js", import.meta.url), "utf8");
// Se evalúa en este mismo contexto (no en vm) para que deepEqual compare objetos normales;
// «globalThis» se sustituye por un objeto propio para no tocar el global de Node.
const ctx = {};
new Function("globalThis", codigo)(ctx);
const P = ctx.ToolsDoProgreso;

const unidades = [
  { id: "A01", sesiones: [{ id: "A01.1", href: "a/a01-1.qmd" }, { id: "A01.2", href: "a/a01-2.qmd" }] },
  { id: "B01", sesiones: [{ id: "B01.1", href: "b/b01-1.qmd" }] },
];

test("la fecha de hoy es local, no UTC", () => {
  assert.equal(P.hoy(new Date(2026, 11, 31, 23, 30)), "2026-12-31");
});

test("normaliza descarta lo que no entiende", () => {
  const e = P.normaliza({ version: 1, sesiones: { "A01.1": { estudiado: "2026-12-11", raro: 1 }, "x": {} },
                         dominadas: ["A01", "mal", "A01"], ultima: "Z99.9" });
  assert.deepEqual(Object.keys(e.sesiones), ["A01.1"]);
  assert.equal(e.sesiones["A01.1"].practicado, null);
  assert.deepEqual([...e.dominadas], ["A01"]);
  assert.equal(e.ultima, null);
  assert.deepEqual(P.normaliza({ version: 2 }).sesiones, {});
});

test("marca registra fecha, nota y última sesión", () => {
  let e = P.marca(P.vacio(), "A01.1", "estudiado", true, "2026-12-11");
  e = P.marca(e, "A01.1", "nota", "¿rg o grep?", "2026-12-12");
  assert.equal(e.sesiones["A01.1"].estudiado, "2026-12-11");
  assert.equal(e.sesiones["A01.1"].visto, "2026-12-12");
  assert.equal(e.ultima, "A01.1");
  e = P.marca(e, "A01.1", "estudiado", false, "2026-12-13");
  assert.equal(e.sesiones["A01.1"].estudiado, null);
  assert.throws(() => P.marca(e, "A01.1", "otro", true));
});

test("importar une sin borrar: gana la primera fecha y se conservan ambas notas", () => {
  const casa = P.marca(P.marca(P.vacio(), "A01.1", "estudiado", true, "2026-12-10"), "A01.1", "nota", "casa", "2026-12-10");
  let despacho = P.marca(P.vacio(), "A01.1", "estudiado", true, "2026-12-12");
  despacho = P.marca(despacho, "A01.1", "nota", "despacho", "2026-12-12");
  despacho = P.marca(despacho, "B01.1", "verificado", true, "2026-12-12");
  despacho = P.dominar(despacho, "A07", true);
  const r = P.fusiona(casa, despacho);
  assert.equal(r.sesiones["A01.1"].estudiado, "2026-12-10");
  assert.equal(r.sesiones["A01.1"].nota, "casa\ndespacho");
  assert.equal(r.sesiones["A01.1"].visto, "2026-12-12");
  assert.equal(r.sesiones["B01.1"].verificado, "2026-12-12");
  assert.deepEqual([...r.dominadas], ["A07"]);
  assert.equal(r.ultima, "B01.1");
  assert.deepEqual(P.fusiona(r, r), r, "importar dos veces no cambia nada");
});

test("resumen cuenta la semana de los últimos 7 días", () => {
  let e = P.marca(P.vacio(), "A01.1", "verificado", true, "2026-12-05");
  e = P.marca(e, "A01.2", "estudiado", true, "2026-12-11");
  const r = P.resumen(e, "2026-12-11");
  assert.equal(r.semana, 2);
  assert.equal(P.resumen(e, "2026-12-12").semana, 1);
  assert.equal(r.verificadas, 1);
});

test("siguiente: retoma, continúa con la misma herramienta o propone una nueva", () => {
  assert.equal(P.siguiente(P.vacio(), unidades).id, "A01.1");
  let e = P.marca(P.vacio(), "A01.1", "estudiado", true);
  assert.equal(P.siguiente(e, unidades).motivo, "retomar");
  e = P.marca(e, "A01.1", "verificado", true);
  const s = P.siguiente(e, unidades);
  assert.equal(s.id, "A01.2");
  assert.equal(s.motivo, "continuar");
  e = P.dominar(P.vacio(), "A01", true);
  assert.equal(P.siguiente(e, unidades).id, "B01.1", "no propone unidades que ya dominas");
  assert.equal(P.siguiente(P.vacio(), []), null);
});

test("nivel, actividad de los últimos días y racha", () => {
  let e = P.marca(P.vacio(), "A01.1", "estudiado", true, "2026-12-09");
  e = P.marca(e, "A01.1", "practicado", true, "2026-12-10");
  e = P.marca(e, "A01.2", "estudiado", true, "2026-12-11");
  assert.equal(P.nivel(e.sesiones["A01.1"]), 2);
  assert.equal(P.nivel(undefined), 0);
  const a = P.actividad(e, "2026-12-11", 4);
  assert.deepEqual(a.map((d) => d.n), [0, 1, 1, 1]);
  assert.equal(a[3].fecha, "2026-12-11");
  assert.equal(P.racha(e, "2026-12-11"), 3);
  assert.equal(P.racha(e, "2026-12-12"), 3, "hoy sin actividad todavía no rompe la racha");
  assert.equal(P.racha(e, "2026-12-13"), 0);
});
