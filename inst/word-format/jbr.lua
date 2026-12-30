-- Keeps the Word output consistent with JBR's layout rules.

-- 1. Lists: use the double-spaced body style instead of Pandoc's tight one.
local function loosen(list)
  for _, item in ipairs(list.content) do
    for i, block in ipairs(item) do
      if block.t == "Plain" then item[i] = pandoc.Para(block.content) end
    end
  end
  return list
end

-- 2. Numbered equations: centre the equation, right-align its number.
--    bookdown writes the number as "\qquad(1)" inside the maths.
local function equation(p)
  if #p.content ~= 1 or p.content[1].t ~= "Math" then return nil end
  local m = p.content[1]
  if m.mathtype ~= "DisplayMath" then return nil end
  local tex = m.text:gsub("\\begin{equation%*?}", ""):gsub("\\end{equation%*?}", "")
  tex = tex:gsub("^%s+", ""):gsub("%s+$", "")
  local body, num = tex:match("^(.-)%s*\\qquad%s*\\text{(%b())}$")
  if not body then body, num = tex:match("^(.-)%s*\\qquad%s*(%(%d+%))$") end
  if not body then return nil end
  local tab = pandoc.RawInline("openxml", "<w:r><w:tab/></w:r>")
  return pandoc.Div(
    pandoc.Para({ tab, pandoc.Math("InlineMath", body), tab, pandoc.Str(num) }),
    pandoc.Attr("", {}, { ["custom-style"] = "Equation" }))
end

-- 3. APA 7: "Smith and Jones (2020)" in a sentence, "(Smith & Jones, 2020)" in brackets.
local function narrative(c)
  if c.citations[1].mode ~= "AuthorInText" then return nil end
  for i, x in ipairs(c.content) do
    if x.t == "Str" then
      if x.text:sub(1, 1) == "(" then break end
      if x.text == "&" then c.content[i] = pandoc.Str("and") end
    end
  end
  return c
end

return { { Cite = narrative, BulletList = loosen, OrderedList = loosen, Para = equation } }
