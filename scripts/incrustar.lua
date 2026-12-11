-- =============================================================================
-- incrustar.lua: mete en línea, en cada página HTML, los recursos compartidos
--
--   recursos/iconos.svg         iconos (al principio del cuerpo, una sola vez)
--   recursos/js/progreso.js     progreso personal (solo en el navegador)
--   recursos/js/interfaz.js     copiar órdenes, pasos de la sesión, detalles de interfaz
--
-- En línea, y no con <script src>, para que funcione igual en local, en cualquier
-- subcarpeta y bajo la ruta /toolsdo/ de GitHub Pages.
-- =============================================================================

local function lee(ruta)
  local base = (quarto and quarto.project and quarto.project.directory) or "."
  local f = io.open(base .. "/" .. ruta, "r")
  if f == nil then
    io.stderr:write("AVISO incrustar.lua: no encuentro " .. ruta .. "\n")
    return nil
  end
  local t = f:read("a")
  f:close()
  return t
end

return {
  {
    Pandoc = function(doc)
      if FORMAT == nil or not FORMAT:match("^html") then return nil end
      local iconos = lee("recursos/iconos.svg")
      if iconos then table.insert(doc.blocks, 1, pandoc.RawBlock("html", iconos)) end
      for _, js in ipairs({ "recursos/js/progreso.js", "recursos/js/interfaz.js" }) do
        local t = lee(js)
        if t then table.insert(doc.blocks, pandoc.RawBlock("html", "<script>\n" .. t .. "\n</script>")) end
      end
      return doc
    end
  }
}
