-- Turns what Pandoc reads from a .tex file into the syntax bookdown expects,
-- so numbering and cross-references survive. Used by build.R.

local kind = {}      -- original label -> "tab", "fig", "eq" or "sec"
local appendix = {}  -- original label -> number such as "A.1", for appendix items
local auto = 0

local function clean(id)               -- bookdown allows letters, digits and "-"
  local s = id:gsub("^%a+:", "", 1):gsub("[^%w%-]", "-")
  return s
end
local function sec(id) return (id:gsub("[^%w%-]", "-")) end
local function raw(s) return pandoc.RawInline("markdown", s) end
local function rawblock(s) return pandoc.RawBlock("markdown", s) end
local function note(s)                 -- build.R reads this file and lists the problems
  local f = io.open("_checks.txt", "a"); f:write(s, "\n"); f:close()
end

local function first_word(p) return p.content[1] and p.content[1].t == "Str" and p.content[1].text or "" end

-- Pandoc 3.7 and later keep the LaTeX environment around display maths; earlier
-- versions remove it. Bring both to the same form: bare maths, or "aligned" etc.
local inner = { align = "aligned", flalign = "aligned", eqnarray = "aligned", alignat = "aligned",
                gather = "gathered", multline = "gathered" }
local function bare(m)
  if m.mathtype ~= "DisplayMath" then return nil end
  local env, body = m.text:match("^%s*\\begin{(%a+)%*?}(.*)\\end{%a+%*?}%s*$")
  if env == "alignat" then body = body:gsub("^%s*{%d+}", "") end
  if env == "eqnarray" then body = body:gsub("&%s*([=<>]+)%s*&", "&%1") end
  if env == "equation" or env == "displaymath" then
    m.text = body
  elseif inner[env] then
    m.text = "\\begin{" .. inner[env] .. "}" .. body .. "\\end{" .. inner[env] .. "}"
  else return nil end
  return m
end

local function scan(doc)               -- reads the paper in order, collecting labels
  local letter, n = nil, {}
  local function add(id, k)
    if id == "" then return end
    kind[id] = k
    if letter and k ~= "sec" then
      n[k] = (n[k] or 0) + 1
      appendix[id] = letter .. "." .. n[k]
    end
  end
  doc:walk({
    traverse = "topdown",
    Para   = function(p)
      local l = first_word(p):match("^APPENDIXMARK%-(%w+)$")
      if l then letter, n = l, {} end
    end,
    Header = function(h) add(h.identifier, "sec") end,
    Table  = function(t) if not kind[t.identifier] then add(t.identifier, "tab") end end,
    Figure = function(f) add(f.identifier, "fig") end,
    Div    = function(d)
      if d.content[1] and d.content[1].t == "Table" then add(d.identifier, "tab") end
    end,
    Math   = function(m) for l in m.text:gmatch("\\label{([^}]+)}") do add(l, "eq") end end,
  })
end

local function tagged(blocks, id, k)
  local inl = pandoc.utils.blocks_to_inlines(blocks)
  local name = k == "tab" and "Table " or "Figure "
  if appendix[id] then table.insert(inl, 1, raw(name .. appendix[id] .. ": "))
  else table.insert(inl, 1, raw("(\\#" .. k .. ":" .. clean(id) .. ") ")) end
  return inl
end

local names = { tab = "Table ", fig = "Figure ", eq = "Equation ", sec = "Section " }

local function resolve(target, with_name)
  local out = {}
  for t in target:gmatch("[^,%s]+") do
    local k = kind[t]
    if not k then
      note("\\ref{" .. t .. "} points to a label that was not found")
      out[#out + 1] = "**CHECK REF " .. t .. "**"
    else
      local s
      if appendix[t] then s = k == "eq" and "(" .. appendix[t] .. ")" or appendix[t]
      elseif k == "sec" then s = "\\@ref(" .. sec(t) .. ")"
      else s = "\\@ref(" .. k .. ":" .. clean(t) .. ")" end
      out[#out + 1] = ((with_name and #out == 0) and names[k] or "") .. s
    end
  end
  return raw(table.concat(out, ", "))
end

-- Layout commands that mean nothing in Word and can be dropped in silence
local harmless = {}
for w in ([[maketitle noindent centering doublespacing singlespacing onehalfspacing
  small footnotesize scriptsize normalsize large Large bigskip medskip smallskip vspace hspace
  vfill hfill FloatBarrier bibliographystyle setcounter renewcommand newcommand appendix
  label par indent null thispagestyle pagestyle linenumbers setlength addtolength raggedright
  sloppy phantomsection addcontentsline hline itemsep pagenumbering]]):gmatch("%S+") do harmless[w] = true end

local function unknown(text)
  local cmd = text:match("^\\(%a+)")
  if not cmd or not harmless[cmd] then
    note("not converted, so it is missing in Word: " .. text:sub(1, 70):gsub("%s+", " "))
  end
end

local convert = {
  Link = function(l)
    local target = l.attributes["reference"]
    if not target then return nil end
    return resolve(target, false)
  end,

  Math = function(m)                   -- significance stars: $^{**}$ becomes text
    local s = m.mathtype == "InlineMath" and m.text:match("^%^{?([%*%a%d,]+)}?$")
    if s then return pandoc.Superscript(s) end
  end,

  Header = function(h)
    if h.identifier ~= "" then h.identifier = sec(h.identifier) end
    return h
  end,

  Para = function(p)
    local w = first_word(p)
    if w:match("^APPENDIXMARK") then return {} end
    if w == "TABLENOTEMARK" then
      p.content:remove(1)
      if p.content[1] and p.content[1].t == "Space" then p.content:remove(1) end
      return { rawblock('::: {custom-style="Table Note"}'), p, rawblock(":::") }
    end
    -- numbered equations
    local out, inl, hit = pandoc.List(), pandoc.List(), false
    for _, x in ipairs(p.content) do
      local label = x.t == "Math" and x.mathtype == "DisplayMath" and x.text:match("\\label{([^}]+)}")
      if label then
        local _, count = x.text:gsub("\\label{", "")
        if count > 1 then
          note("an equation has " .. count .. " labels; only '" .. label .. "' was kept, so split it up")
        end
        hit = true
        if #inl > 0 then out:insert(pandoc.Para(inl)); inl = pandoc.List() end
        local tex = x.text:gsub("%s*\\label{[^}]+}%s*", "\n"):gsub("^%s+", ""):gsub("%s+$", "")
        if appendix[label] then
          out:insert(rawblock("$$\n" .. tex .. " \\qquad \\text{(" .. appendix[label] .. ")}\n$$"))
        else out:insert(rawblock("\\begin{equation}\n" .. tex ..
          "\n(\\#eq:" .. clean(label) .. ")\n\\end{equation}")) end
      elseif not (#inl == 0 and (x.t == "SoftBreak" or x.t == "Space")) then
        inl:insert(x)
      end
    end
    if not hit then return nil end
    if #inl > 0 then out:insert(pandoc.Para(inl)) end
    return out
  end,

  Div = function(d)
    if d.content[1] and d.content[1].t == "Table" and kind[d.identifier] == "tab" then
      local t = d.content[1]
      t.caption.long = { pandoc.Plain(tagged(t.caption.long, d.identifier, "tab")) }
      t.identifier = ""
      t.classes = { "done" }
      d.content[1] = t
      return d.content
    end
    if d.classes:includes("center") then
      local p = d.content[1]           -- the repeated title: centred and bold
      if #d.content == 1 and p.t == "Para" and #p.content == 1 and p.content[1].t == "Strong" then
        return { rawblock('::: {custom-style="Title"}'), pandoc.Para(p.content[1].content), rawblock(":::") }
      end
      return d.content
    end
  end,

  Table = function(t)
    if t.classes:includes("done") then t.classes = {}; return t end
    if t.identifier == "" and #t.caption.long == 0 then return nil end
    if t.identifier == "" then
      auto = auto + 1
      t.identifier = "tab:unlabelled-" .. auto
      note("a table has a caption but no \\label")
    end
    t.caption.long = { pandoc.Plain(tagged(t.caption.long, t.identifier, "tab")) }
    t.identifier = ""
    return t
  end,

  Figure = function(f)
    local imgs = pandoc.List()
    f:walk({ Image = function(i) imgs:insert(i) end })
    if #imgs ~= 1 then
      note("figure '" .. f.identifier .. "' holds " .. #imgs .. " images; JBR wants one image per file")
    end
    if f.identifier == "" then
      auto = auto + 1
      f.identifier = "fig:unlabelled-" .. auto
      note("a figure has no \\label")
    end
    local out = pandoc.List()
    for n, i in ipairs(imgs) do
      local cap = n == 1 and tagged(f.caption.long, f.identifier, "fig") or pandoc.Inlines({})
      out:insert(pandoc.Para({ pandoc.Image(cap, i.src) }))
    end
    return out
  end,

  RawBlock = function(r)
    if r.format == "markdown" then return nil end
    if r.text:match("^\\newpage") or r.text:match("^\\clearpage") or r.text:match("^\\pagebreak") then
      return rawblock("\\newpage")
    end
    if r.text:match("^\\printbibliography") or r.text:match("^\\bibliography{") then
      return { rawblock("# References {-}"), rawblock("::: {#refs}\n:::") }
    end
    unknown(r.text)
    return {}
  end,

  RawInline = function(r)
    if r.format == "markdown" then return nil end
    local cmd, target = r.text:match("^\\(%a+)%*?{([^}]+)}")
    if cmd == "ref" or cmd == "eqref" then return resolve(target, false) end
    if cmd == "autoref" or cmd == "cref" or cmd == "Cref" then return resolve(target, true) end
    unknown(r.text)
    return {}
  end,
}

return { { Pandoc = function(doc)
  doc = doc:walk({ Math = bare })
  scan(doc)
  doc = doc:walk({ Cite = function(c) c.content = {}; return c end })
  return doc:walk({ Div = convert.Div })
            :walk({ Table = convert.Table, Figure = convert.Figure })
            :walk({ RawBlock = convert.RawBlock, RawInline = convert.RawInline })
            :walk({ Link = convert.Link, Header = convert.Header, Math = convert.Math, Para = convert.Para })
end } }
