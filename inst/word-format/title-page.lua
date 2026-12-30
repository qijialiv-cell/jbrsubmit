-- Centres the author block (everything before the first heading).
function Pandoc(doc)
  local front, rest = pandoc.List(), pandoc.List()
  for _, b in ipairs(doc.blocks) do
    if #rest > 0 or b.t == "Header" then rest:insert(b) else front:insert(b) end
  end
  if #front > 0 then
    rest:insert(1, pandoc.Div(front, pandoc.Attr("", {}, { ["custom-style"] = "Author" })))
  end
  return pandoc.Pandoc(rest, doc.meta)
end
