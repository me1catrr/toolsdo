-- =============================================================================
-- mapa.lua: dibuja el mapa de conocimientos y el catálogo a partir de los metadatos
--
--   ::: {#mapa}            bloques y unidades de _temario.yml
--   ::: {#bloques}         tarjetas de acceso a los bloques (portada)
--   ::: {#catalogo}        tabla de _catalogo.yml, con buscador
--   ::: {#etapa}           sesiones desarrolladas, por semanas y en orden (portada)
--   ::: {#datos-toolsdo}   temario y catálogo en JSON para el JavaScript de la página
--
-- Así el contenido vive en un solo sitio (los .yml) y las páginas no lo repiten.
-- Solo actúa en HTML. Si faltan los metadatos, avisa y deja el div como está.
-- =============================================================================

local s = pandoc.utils.stringify
local temario, catalogo

local function es_html()
  return FORMAT ~= nil and FORMAT:match("^html") ~= nil
end

local function esc(t)
  return (tostring(t):gsub("[&<>\"']", { ["&"] = "&amp;", ["<"] = "&lt;", [">"] = "&gt;",
                                          ['"'] = "&quot;", ["'"] = "&#39;" }))
end

-- Ruta relativa a la raíz del sitio desde la página actual (para los enlaces).
local function raiz()
  local off = quarto and quarto.project and quarto.project.offset or "."
  if off == nil or off == "" then off = "." end
  return off .. "/"
end

local function icono(id)
  return '<svg class="td-i" aria-hidden="true"><use href="#' .. id .. '"></use></svg>'
end

-- Icono de cada bloque (los que no aparecen usan el genérico).
local iconos_bloque = { A = "i-terminal", B = "i-libro", C = "i-diagnostico", D = "i-subir",
                        E = "i-comprobar", L = "i-enlace" }
local function icono_bloque(id) return icono(iconos_bloque[id] or "i-bloques") end

local function html_ruta(href) return raiz() .. esc(href:gsub("%.qmd$", ".html")) end

local function lista(v)
  if v == nil then return {} end
  local r = {}
  for _, x in ipairs(v) do table.insert(r, x) end
  return r
end

local function sesiones(u)
  local r = {}
  for _, ses in ipairs(lista(u.sesiones)) do
    table.insert(r, { id = s(ses.id), titulo = s(ses.titulo), href = s(ses.href),
                      semana = ses.semana and s(ses.semana) or "1" })
  end
  return r
end

local function html_mapa()
  local partes = { '<div class="td-mapa">' }
  for _, b in ipairs(lista(temario.bloques)) do
    local activo = false
    for _, u in ipairs(lista(b.unidades)) do if #sesiones(u) > 0 then activo = true end end
    table.insert(partes, string.format('<section class="td-bloque%s" id="bloque-%s"><header><span class="td-bloque-ico">%s</span><div><h2><span class="td-letra">%s</span>%s</h2><p class="td-resumen">%s</p></div>%s</header><ul>',
      activo and " td-activo" or "", esc(s(b.id)), icono_bloque(s(b.id)), esc(s(b.id)), esc(s(b.titulo)), esc(s(b.resumen)),
      activo and '<span class="td-insignia">En curso</span>' or ""))
    for _, u in ipairs(lista(b.unidades)) do
      local ses = sesiones(u)
      local clase = "td-unidad"
      if u.optativa and s(u.optativa) == "true" then clase = clase .. " td-optativa" end
      if #ses == 0 then clase = clase .. " td-pendiente" end
      local detalle
      if #ses == 0 then
        detalle = '<span class="td-estado">por desarrollar</span>'
      else
        local enlaces = {}
        for _, x in ipairs(ses) do
          table.insert(enlaces, string.format('<a class="td-chip" href="%s" data-sesion="%s" title="%s">%s</a>',
            html_ruta(x.href), esc(x.id), esc(x.titulo), esc(x.id)))
        end
        detalle = '<span class="td-chips">' .. table.concat(enlaces) .. '</span>'
      end
      table.insert(partes, string.format('<li class="%s" id="unidad-%s" data-unidad="%s"><span class="td-unidad-id">%s</span><span class="td-unidad-tit">%s</span>%s</li>',
        clase, esc(s(u.id)), esc(s(u.id)), esc(s(u.id)), esc(s(u.titulo)), detalle))
    end
    table.insert(partes, '</ul></section>')
  end
  table.insert(partes, '</div>')
  return table.concat(partes)
end

local function html_bloques()
  local partes = { '<div class="td-tarjetas">' }
  for _, b in ipairs(lista(temario.bloques)) do
    table.insert(partes, string.format('<a class="td-tarjeta" href="%smapa.html#bloque-%s"><span class="td-tarjeta-ico">%s</span><span><b>%s</b><span>%s</span></span></a>',
      raiz(), esc(s(b.id)), icono_bloque(s(b.id)), esc(s(b.titulo)), esc(s(b.resumen))))
  end
  table.insert(partes, '</div>')
  return table.concat(partes)
end

-- «A01.1, A02.1» → chips: enlace a la sesión si está desarrollada; si no, a la unidad en el mapa.
local function chips_unidades(texto)
  local rutas = {}
  for _, b in ipairs(lista(temario.bloques)) do
    for _, u in ipairs(lista(b.unidades)) do
      for _, x in ipairs(sesiones(u)) do rutas[x.id] = x.href end
    end
  end
  local r = {}
  for id in texto:gmatch("[%u]%d%d[%.%d]*") do
    if rutas[id] then
      table.insert(r, string.format('<a class="td-chip" href="%s" data-sesion="%s">%s</a>', html_ruta(rutas[id]), esc(id), esc(id)))
    else
      local u = id:match("^(%u%d%d)")
      table.insert(r, string.format('<a class="td-chip td-chip-mapa" href="%smapa.html#unidad-%s">%s</a>', raiz(), esc(u), esc(id)))
    end
  end
  return '<span class="td-chips">' .. table.concat(r) .. '</span>'
end

local function html_catalogo()
  local filas = {}
  for _, c in ipairs(lista(catalogo)) do
    local alt = s(c.alternativa or "")
    table.insert(filas, string.format('<tr><td class="td-cat-nec">%s</td><td class="td-cat-her">%s</td><td class="td-cat-alt">%s</td><td>%s</td></tr>',
      esc(s(c.necesidad)), esc(s(c.herramienta)), alt ~= "" and esc(alt) or '<span class="td-tenue">—</span>', chips_unidades(s(c.unidades))))
  end
  return '<div class="td-buscador"><label class="visually-hidden" for="td-filtro">Busca una necesidad o una herramienta</label>' ..
    icono("i-buscar") .. '<input id="td-filtro" type="search" autocomplete="off" placeholder="Busca una necesidad o una herramienta: informe PDF, log, rama…">' ..
    '<span id="td-cuenta" class="td-cuenta" aria-live="polite"></span></div>' ..
    '<div class="table-responsive"><table class="table td-catalogo"><thead><tr><th>Necesidad</th><th>Herramienta</th>' ..
    '<th>Mejor otra cuando…</th><th>Dónde se aprende</th></tr></thead><tbody>' .. table.concat(filas) ..
    '</tbody></table></div><p id="td-sin-resultados" class="td-vacio" hidden>Nada en el catálogo todavía. Apúntalo en la bandeja de CONTINUIDAD.md.</p>'
end

-- Sesiones desarrolladas, en el orden del temario y agrupadas por semanas: el itinerario
-- de la etapa en curso. Con más de una semana se dibujan pestañas; progreso.js abre la
-- semana de la siguiente sesión pendiente. Sin JavaScript se ve la primera.
local function html_etapa()
  local grupos, orden = {}, {}
  for _, b in ipairs(lista(temario.bloques)) do
    for _, u in ipairs(lista(b.unidades)) do
      for _, x in ipairs(sesiones(u)) do
        local w = tonumber(x.semana) or 1
        if not grupos[w] then grupos[w] = {}; table.insert(orden, w) end
        table.insert(grupos[w], { x = x, u = u })
      end
    end
  end
  table.sort(orden)
  local titulos = {}
  for _, w in ipairs(lista(temario.semanas)) do titulos[tonumber(s(w.n))] = s(w.titulo) end

  local partes = { '<div class="td-semanas">' }
  if #orden > 1 then
    table.insert(partes, '<div class="td-semana-tabs" role="tablist" aria-label="Semanas de la etapa">')
    for i, w in ipairs(orden) do
      table.insert(partes, string.format(
        '<button type="button" role="tab" id="td-tab-%d" aria-controls="td-semana-%d" aria-selected="%s" tabindex="%s" data-semana="%d">' ..
        '<b>Semana %d</b><span>%s</span><em class="td-semana-cifra" data-semana-cifra="%d"></em></button>',
        w, w, i == 1 and "true" or "false", i == 1 and "0" or "-1", w, w, esc(titulos[w] or ""), w))
    end
    table.insert(partes, '</div>')
  end
  for i, w in ipairs(orden) do
    table.insert(partes, string.format('<ol class="td-etapa" id="td-semana-%d" data-semana="%d"%s%s>', w, w,
      #orden > 1 and string.format(' role="tabpanel" aria-labelledby="td-tab-%d"', w) or "",
      i == 1 and "" or " hidden"))
    for n, e in ipairs(grupos[w]) do
      table.insert(partes, string.format(
        '<li><a class="td-etapa-item" href="%s" data-sesion="%s"><span class="td-etapa-num">%d</span>' ..
        '<span class="td-etapa-txt"><small>%s · %s</small><b>%s</b></span>' ..
        '<span class="td-etapa-estado" aria-hidden="true">%s</span></a></li>',
        html_ruta(e.x.href), esc(e.x.id), n, esc(e.x.id), esc(s(e.u.titulo)), esc(e.x.titulo), icono("i-hecho")))
    end
    table.insert(partes, '</ol>')
  end
  table.insert(partes, '</div>')
  return table.concat(partes)
end

-- JSON mínimo (solo cadenas, listas y tablas) para no depender de librerías.
local function json(v)
  if type(v) == "table" then
    if #v > 0 or next(v) == nil then
      local r = {}
      for _, x in ipairs(v) do table.insert(r, json(x)) end
      return "[" .. table.concat(r, ",") .. "]"
    end
    local r = {}
    for k, x in pairs(v) do table.insert(r, json(tostring(k)) .. ":" .. json(x)) end
    table.sort(r)
    return "{" .. table.concat(r, ",") .. "}"
  end
  local t = tostring(v):gsub('[%c"\\]', function(c)
    if c == '"' then return '\\"' elseif c == "\\" then return "\\\\" end
    return string.format("\\u%04x", c:byte())
  end)
  return '"' .. t:gsub("</", "<\\/") .. '"'
end

local function html_datos()
  local unidades = {}
  for _, b in ipairs(lista(temario.bloques)) do
    for _, u in ipairs(lista(b.unidades)) do
      table.insert(unidades, { id = s(u.id), titulo = s(u.titulo), bloque = s(b.id), sesiones = sesiones(u) })
    end
  end
  local cat = {}
  for _, c in ipairs(lista(catalogo)) do
    table.insert(cat, { necesidad = s(c.necesidad), herramienta = s(c.herramienta), unidades = s(c.unidades) })
  end
  return '<script type="application/json" id="toolsdo-datos">' ..
    json({ raiz = raiz(), unidades = unidades, catalogo = cat }) .. '</script>'
end

local generadores = { mapa = html_mapa, bloques = html_bloques, catalogo = html_catalogo,
                      etapa = html_etapa, ["datos-toolsdo"] = html_datos }

return {
  {
    Meta = function(m)
      temario = m.temario
      catalogo = m.catalogo
    end
  },
  {
    Div = function(el)
      local g = generadores[el.identifier]
      if not es_html() or g == nil then return nil end
      if temario == nil or catalogo == nil then
        io.stderr:write("AVISO mapa.lua: faltan _temario.yml o _catalogo.yml en los metadatos\n")
        return nil
      end
      el.content = { pandoc.RawBlock("html", g()) }
      return el
    end
  }
}
