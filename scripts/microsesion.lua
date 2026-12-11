-- =============================================================================
-- microsesion.lua: da forma a una microsesión de 30 minutos
--
-- Cabecera de la página:
--   microsesion:
--     id: A01.1                 identificador estable
--     duracion: 30              minutos
--     objetivo: "…"             una frase
--     requisitos: ["…"]         conocimientos previos
--     evidencia: documentado    documentado | simulado | ejecutado | revisado
--     comprobado: "rg 14.1 · 11/12/2026"   herramienta, versión y fecha
--     referencias:
--       - {texto: "…", url: "https://…"}
--
-- Cuerpo: cinco divs ::: {.paso tipo="comprender|practicar|aplicar|comprobar|registrar"}.
-- En pantalla solo se ven los cinco pasos; los metadatos van a la cabecera breve y a una
-- «Ficha técnica» plegada al final. El paso «registrar» recibe los tres controles de
-- progreso (estudiado, practicado, comprendido y verificado), que maneja progreso.js.
-- =============================================================================

local s = pandoc.utils.stringify
local ficha

local pasos = {
  comprender = { "Comprender", 5, "i-libro", 1 },
  practicar  = { "Practicar", 15, "i-terminal", 2 },
  aplicar    = { "Aplicar", 5, "i-enlace", 3 },
  comprobar  = { "Comprobar", 3, "i-comprobar", 4 },
  registrar  = { "Registrar", 2, "i-lapiz", 5 },
}
local orden_pasos = { "comprender", "practicar", "aplicar", "comprobar", "registrar" }

-- Estado de evidencia: etiqueta visible y explicación (atributo title).
local evidencias = {
  documentado = { "Documentado", "Según la documentación oficial; no ejecutado al preparar la sesión." },
  simulado    = { "Simulado", "Probado en un entorno simulado, no en el real." },
  ejecutado   = { "Ejecutado", "Órdenes ejecutadas y salidas comprobadas al preparar la sesión." },
  revisado    = { "Revisado", "Ejecutado y revisado después por Rafael." },
}

local function esc(t)
  return (tostring(t):gsub("[&<>\"']", { ["&"] = "&amp;", ["<"] = "&lt;", [">"] = "&gt;",
                                          ['"'] = "&quot;", ["'"] = "&#39;" }))
end

local function icono(id)
  return '<svg class="td-i" aria-hidden="true"><use href="#' .. id .. '"></use></svg>'
end

local function es_html()
  return FORMAT ~= nil and FORMAT:match("^html") ~= nil
end

-- Ruta de cada sesión desarrollada (para enlazar los requisitos).
local rutas = {}
local function lee_rutas(temario)
  if temario == nil then return end
  for _, b in ipairs(temario.bloques or {}) do
    for _, u in ipairs(b.unidades or {}) do
      for _, ses in ipairs(u.sesiones or {}) do rutas[s(ses.id)] = s(ses.href) end
    end
  end
end

local function raiz()
  local off = quarto and quarto.project and quarto.project.offset or "."
  if off == nil or off == "" then off = "." end
  return off .. "/"
end

local function registro(id)
  local estados = {
    { "estudiado", "Estudiado", "He leído la idea y la entiendo" },
    { "practicado", "Practicado", "He hecho la práctica en mi terminal" },
    { "verificado", "Comprendido y verificado", "Respondo a la comprobación sin mirar" },
  }
  local partes = { string.format('<fieldset class="td-registro" data-sesion="%s"><legend>Mi registro <span>%s</span></legend><div class="td-opciones">', esc(id), esc(id)) }
  for i, e in ipairs(estados) do
    table.insert(partes, string.format(
      '<label class="td-opcion"><input type="checkbox" data-estado="%s"><span class="td-opcion-marca">%s</span>' ..
      '<span class="td-opcion-txt"><b>%s</b><small>%s</small></span><span class="td-opcion-num" aria-hidden="true">%d</span></label>',
      e[1], icono("i-hecho"), e[2], e[3], i))
  end
  table.insert(partes, '</div><label class="td-nota"><span>Dudas o pendientes</span><textarea data-nota rows="2" placeholder="Lo que quieras repasar otro día"></textarea></label>')
  table.insert(partes, '<p class="td-guardado" aria-live="polite"></p></fieldset>')
  return pandoc.RawBlock("html", table.concat(partes))
end

local function Div(el)
  if not es_html() or ficha == nil or not el.classes:includes("paso") then return nil end
  local tipo = el.attributes["tipo"]
  local p = pasos[tipo or ""]
  if p == nil then
    io.stderr:write("AVISO microsesion.lua: paso sin tipo válido (" .. tostring(tipo) .. ")\n")
    return nil
  end
  local minutos = el.attributes["min"] or tostring(p[2])
  local titulo = pandoc.RawBlock("html", string.format(
    '<h2 class="td-paso-titulo" id="paso-%s"><span class="td-paso-ico">%s</span>' ..
    '<span class="td-paso-nombre"><span class="td-paso-num">Paso %d de 5</span>%s</span>' ..
    '<span class="td-min">%s%s min</span></h2>',
    tipo, icono(p[3]), p[4], p[1], icono("i-reloj"), esc(minutos)))
  table.insert(el.content, 1, titulo)
  if tipo == "registrar" then table.insert(el.content, registro(s(ficha.id))) end
  el.classes:insert("td-paso-" .. tipo)
  el.attributes["tipo"] = nil
  el.attributes["min"] = nil
  return el
end

local function requisitos_html()
  local r = {}
  for _, x in ipairs(ficha.requisitos or {}) do
    local t = s(x)
    local id = t:match("^(%u%d%d%.%d+)")
    if id and rutas[id] then
      table.insert(r, string.format('<a href="%s%s" title="%s">%s</a>', raiz(),
        esc(rutas[id]:gsub("%.qmd$", ".html")), esc(t), esc(id)))
    end
  end
  if #r == 0 then return '<li class="td-meta-req">Sin requisitos</li>' end
  return '<li class="td-meta-req">Antes: ' .. table.concat(r, ", ") .. '</li>'
end

local function cabecera()
  local ev = s(ficha.evidencia or "documentado")
  local e = evidencias[ev] or evidencias.documentado
  local cab = string.format(
    '<div class="td-sesion"><p class="td-objetivo">%s</p><ul class="td-meta">' ..
    '<li>%s%s min</li><li class="td-ev td-ev-%s" title="%s">%s%s</li>%s</ul></div>',
    esc(s(ficha.objetivo or "")), icono("i-reloj"), esc(s(ficha.duracion or "30")),
    esc(ev), esc(e[2]), icono(ev == "documentado" and "i-libro" or "i-hecho"), e[1], requisitos_html())
  local nav = { '<nav class="td-pasos" aria-label="Pasos de la sesión"><ol>' }
  for _, t in ipairs(orden_pasos) do
    table.insert(nav, string.format(
      '<li style="--peso:%d"><a href="#paso-%s" data-paso="%s">%s<span class="td-pasos-txt">%s</span><span class="td-pasos-min">%d′</span></a></li>',
      pasos[t][2], t, t, icono(pasos[t][3]), pasos[t][1], pasos[t][2]))
  end
  table.insert(nav, '</ol></nav>')
  return { pandoc.RawBlock("html", cab), pandoc.RawBlock("html", table.concat(nav)) }
end

local function ficha_tecnica()
  local ev = s(ficha.evidencia or "documentado")
  if not evidencias[ev] then
    io.stderr:write("AVISO microsesion.lua: evidencia desconocida («" .. ev .. "»)\n")
  end
  local e = evidencias[ev] or evidencias.documentado
  local req = {}
  for _, r in ipairs(ficha.requisitos or {}) do table.insert(req, "<li>" .. esc(s(r)) .. "</li>") end
  local refs = {}
  for _, r in ipairs(ficha.referencias or {}) do
    table.insert(refs, string.format('<li><a href="%s">%s</a></li>', esc(s(r.url)), esc(s(r.texto))))
  end
  return pandoc.RawBlock("html", string.format(
    '<details class="td-ficha"><summary>Ficha técnica</summary><dl>' ..
    '<dt>Identificador</dt><dd><code>%s</code></dd><dt>Estado</dt><dd><span class="td-ev td-ev-%s">%s</span> %s</dd>' ..
    '<dt>Comprobado con</dt><dd>%s</dd><dt>Conocimientos previos</dt><dd><ul>%s</ul></dd>' ..
    '<dt>Referencias oficiales</dt><dd><ul>%s</ul></dd></dl></details>',
    esc(s(ficha.id)), esc(ev), e[1], esc(e[2]), esc(s(ficha.comprobado or "sin comprobar")),
    #req > 0 and table.concat(req) or "<li>Ninguno</li>",
    #refs > 0 and table.concat(refs) or "<li>Pendiente</li>"))
end

return {
  { Meta = function(m) ficha = m.microsesion; lee_rutas(m.temario) end },
  { Div = Div },
  {
    Pandoc = function(doc)
      if not es_html() or ficha == nil then return nil end
      local c = cabecera()
      table.insert(doc.blocks, 1, c[2])
      table.insert(doc.blocks, 1, c[1])
      table.insert(doc.blocks, ficha_tecnica())
      return doc
    end
  }
}
