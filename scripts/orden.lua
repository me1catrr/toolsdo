-- =============================================================================
-- orden.lua: cajas de terminal (Ejecutar, Revisar, Diagnóstico) y salidas esperadas
--
--   ::: {.orden data-titulo="Ejecutar · por bloques"}
--   ```bash
--   orden
--   ```
--   **Qué hace.** Explicación breve.
--   :::
--
-- La modalidad sale de la primera palabra del título (Ejecutar, Revisar o Diagnóstico)
-- y lo que sigue a «·» es el subtítulo. Las órdenes forman el cuerpo de la caja y el
-- resto del contenido, la nota de debajo. Mismas tres modalidades que el componente de
-- OpenNeuroMIND: cuando esté disponible aquí, se compara y se unifica el marcado.
--
--   ```{.salida}             salida esperada (texto tal cual)
--   ```{.diff .salida}       salida esperada con resaltado de diff
--
-- El botón «Copiar» nace oculto y lo activa interfaz.js: sin JavaScript no aparece.
-- =============================================================================

local s = pandoc.utils.stringify

local modos = {
  ejecutar    = { "Ejecutar", "i-ejecutar" },
  revisar     = { "Revisar", "i-revisar" },
  diagnostico = { "Diagnóstico", "i-diagnostico" },
}

local function es_html()
  return FORMAT ~= nil and FORMAT:match("^html") ~= nil
end

local function esc(t)
  return (tostring(t):gsub("[&<>\"']", { ["&"] = "&amp;", ["<"] = "&lt;", [">"] = "&gt;",
                                          ['"'] = "&quot;", ["'"] = "&#39;" }))
end

local function icono(id)
  return '<svg class="td-i" aria-hidden="true"><use href="#' .. id .. '"></use></svg>'
end

local function trocea(titulo)
  local primera, resto = titulo:match("^%s*(%S+)%s*(.-)%s*$")
  local clave = (primera or ""):lower():gsub("ó", "o")
  local sub = (resto or ""):gsub("^·%s*", "")
  return clave, sub
end

local function Div(el)
  if not el.classes:includes("orden") then return nil end
  local titulo = el.attributes["data-titulo"] or "Ejecutar"
  local clave, sub = trocea(titulo)
  local modo = modos[clave]
  if modo == nil then
    io.stderr:write("AVISO orden.lua: modalidad desconocida («" .. titulo .. "»)\n")
    clave, modo = "ejecutar", modos.ejecutar
  end

  local cuerpo, nota = {}, {}
  for _, b in ipairs(el.content) do
    if b.t == "CodeBlock" then table.insert(cuerpo, b) else table.insert(nota, b) end
  end

  local cab = pandoc.RawBlock("html", string.format(
    '<div class="orden-cab"><span class="orden-modo">%s%s</span>%s' ..
    '<button type="button" class="orden-copiar" hidden>%s<span>Copiar</span></button></div>',
    icono(modo[2]), modo[1],
    sub ~= "" and ('<span class="orden-sub">' .. esc(sub) .. '</span>') or "",
    icono("i-copiar")))

  local bloques = { cab, pandoc.Div(cuerpo, pandoc.Attr("", { "orden-cuerpo" })) }
  if #nota > 0 then table.insert(bloques, pandoc.Div(nota, pandoc.Attr("", { "orden-nota" }))) end

  local clases = { "orden", "orden-" .. clave }
  return pandoc.Div(bloques, pandoc.Attr(el.identifier, clases, { ["data-modo"] = clave }))
end

local function CodeBlock(el)
  if not el.classes:includes("salida") then return nil end
  local clases = {}
  for _, c in ipairs(el.classes) do if c ~= "salida" then table.insert(clases, c) end end
  el.classes = clases
  local cab = pandoc.RawBlock("html",
    '<div class="td-salida-cab">' .. icono("i-salida") .. 'Salida esperada</div>')
  return pandoc.Div({ cab, el }, pandoc.Attr("", { "td-salida" }))
end

return {
  {
    Div = function(el) if es_html() then return Div(el) end end,
    CodeBlock = function(el) if es_html() then return CodeBlock(el) end end,
  }
}
