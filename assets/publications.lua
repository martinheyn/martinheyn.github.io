--[[
Restyles plain-Markdown publication entries inside a `::: {.publist}` block.

You write (one paragraph per entry, exactly as before):

  **J-14: Title of the paper.** HM Heyn, A Author. 2026. Journal 26 (7). [https://doi.org/...](https://doi.org/...) [Link to pre-print](https://...)

and the site shows:  [J-14]  Title of the paper
                     HM Heyn, A Author. 2026. Journal 26 (7).   (your name highlighted)
                     (DOI) (Pre-print)

The "J-14:" label is optional. Links are moved to small buttons and labelled
automatically (DOI, arXiv, PDF, Pre-print, Full text, ...).
--]]

local HIGHLIGHT_FIRST = "HM"
local HIGHLIGHT_LAST  = "Heyn"

local function trim(inlines)
  local function is_blank(el)
    return el.t == "Space" or el.t == "SoftBreak" or el.t == "LineBreak"
        or (el.t == "Str" and el.text:match("^[%s%.]*$"))
  end
  while #inlines > 0 and is_blank(inlines[1]) do inlines:remove(1) end
  while #inlines > 0 and is_blank(inlines[#inlines]) do inlines:remove(#inlines) end
  return inlines
end

local function label_for(link)
  local text = pandoc.utils.stringify(link.content)
  local url = link.target
  if not text:match("^https?://") and not text:match("^www%.") then
    local t = text:lower()
    if t:match("pre%-?print") then return "Pre-print" end
    if t:match("full text") then return "Full text" end
    return text
  end
  if url:match("doi%.org/") then return "DOI" end
  if url:match("arxiv%.org") then return "arXiv" end
  if url:lower():match("%.pdf") then return "PDF" end
  return "Link"
end

-- Wrap "HM Heyn" (possibly followed by punctuation) in <strong>.
local function highlight_name(inlines)
  local out = pandoc.Inlines{}
  local i = 1
  while i <= #inlines do
    local a, b, c = inlines[i], inlines[i + 1], inlines[i + 2]
    if a.t == "Str" and a.text == HIGHLIGHT_FIRST and b and b.t == "Space"
        and c and c.t == "Str" and c.text:sub(1, #HIGHLIGHT_LAST) == HIGHLIGHT_LAST then
      out:insert(pandoc.Strong{ pandoc.Str(HIGHLIGHT_FIRST), pandoc.Space(), pandoc.Str(HIGHLIGHT_LAST) })
      local rest = c.text:sub(#HIGHLIGHT_LAST + 1)
      if rest ~= "" then out:insert(pandoc.Str(rest)) end
      i = i + 3
    else
      out:insert(a)
      i = i + 1
    end
  end
  return out
end

local function restyle(para)
  local inl = para.content
  if #inl == 0 or inl[1].t ~= "Strong" then return nil end

  -- Title (and optional "J-14:" label)
  local title = inl[1].content:clone()
  local id = nil
  if title[1] and title[1].t == "Str" then
    local m = title[1].text:match("^(%u+%-%d+):$")
    if m then
      id = m
      title:remove(1)
    end
  end
  trim(title)
  local last = title[#title]
  if last and last.t == "Str" then last.text = last.text:gsub("[%.:]$", "") end

  -- Rest: split into description text and links
  local meta, links = pandoc.Inlines{}, pandoc.Inlines{}
  for j = 2, #inl do
    local el = inl[j]
    if el.t == "Link" then
      if #links > 0 then links:insert(pandoc.Space()) end
      links:insert(pandoc.Link(label_for(el), el.target))
    else
      meta:insert(el)
    end
  end
  trim(meta)
  local tail = meta[#meta]
  if tail and not (tail.t == "Str" and tail.text:match("[%.%?!]$")) then
    meta:insert(pandoc.Str("."))
  end

  local content = pandoc.Inlines{}
  local title_span = pandoc.Inlines{}
  if id then title_span:insert(pandoc.Span(id, { class = "pub-id" })) end
  title_span:extend(title)
  content:insert(pandoc.Span(title_span, { class = "pub-title" }))
  if #meta > 0 then content:insert(pandoc.Span(highlight_name(meta), { class = "pub-meta" })) end
  if #links > 0 then content:insert(pandoc.Span(links, { class = "pub-links" })) end
  return pandoc.Div(pandoc.Plain(content), { class = "pub" })
end

function Div(div)
  if not div.classes:includes("publist") then return nil end
  local blocks = pandoc.Blocks{}
  for _, b in ipairs(div.content) do
    if b.t == "Para" then
      blocks:insert(restyle(b) or b)
    else
      blocks:insert(b)
    end
  end
  div.content = blocks
  return div
end
