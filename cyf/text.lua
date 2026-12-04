-- CreateText: teks bergaya CYF (font bitmap, tag [color], [w:n], [next], [func:..], dll.)
local U = require("cyf.util")
local A = require("cyf.assets")
local S = require("cyf.scene")

local T = {}
T.list = {}
T.audio = nil      -- diisi engine: T.audio.playVoice(name)
local SPACING = 3
local FRAMES_PER_CHAR = 2

local Methods, Getters, Setters = {}, {}, {}

------------------------------------------------------------------ parsing
local function hexColor(h)
  if not h or #h < 6 then return nil end
  local r = tonumber(h:sub(1, 2), 16) or 255
  local g = tonumber(h:sub(3, 4), 16) or 255
  local b = tonumber(h:sub(5, 6), 16) or 255
  local a = (#h >= 8) and (tonumber(h:sub(7, 8), 16) or 255) or 255
  return { r / 255, g / 255, b / 255, a / 255 }
end

local DROPS = {}
local function glyphDrop(def, ch, g)
  local c = def.capH
  if ch == "g" or ch == "j" or ch == "p" or ch == "q" or ch == "y" then return math.max(0, g.h - def.xH) end
  if ch == "," then return math.max(0, g.h - 4) end
  if ch == ";" then return math.max(0, g.h - def.xH) end
  if ch == "-" or ch == "~" then return -math.floor(c * 0.35) end
  if ch == "=" then return -math.floor(c * 0.25) end
  if ch == "+" then return -math.floor(c * 0.15) end
  if ch == "*" or ch == '"' or ch == "'" or ch == "^" or ch == "`" then return -(c - g.h) end
  if ch == "_" then return 2 end
  if ch == "(" or ch == ")" or ch == "[" or ch == "]" or ch == "{" or ch == "}" or ch == "|" then
    return math.floor(c * 0.15)
  end
  return 0
end

local function parseLine(t, str)
  local toks = {}
  local st = {
    font = A.fontDef(t._fontName), color = nil, instant = false, novoice = false,
    voice = nil, speed = 1,
  }
  local i, n = 1, #str
  while i <= n do
    local ch = str:sub(i, i)
    local consumed = false
    if ch == "[" then
      local close = str:find("]", i, true)
      if close then
        local body = str:sub(i + 1, close - 1)
        local name, arg = body:match("^%s*([%a]+)%s*:?%s*(.-)%s*$")
        name = name and name:lower()
        if name == "instant" then
          if arg == "stop" then st.instant = false else st.instant = true end
          consumed = true
        elseif name == "noskip" or name == "skippable" or name == "starcolor" or name == "letters"
            or name == "charspacing" or name == "linespacing" or name == "effect" or name == "mugshot"
            or name == "waitall" or name == "finished" and false then
          consumed = true
        elseif name == "novoice" then st.novoice = true; consumed = true
        elseif name == "voice" then st.voice = arg; st.novoice = false; consumed = true
        elseif name == "font" then
          local d = A.fontDef(arg)
          if d then st.font = d end
          consumed = true
        elseif name == "color" then
          st.color = (arg ~= "") and hexColor(arg) or nil
          consumed = true
        elseif name == "alpha" then
          -- mod ini memakai [alpha:0] / [alpha:1] sebagai sakelar (0 = sembunyi, 1 = tampil);
          -- nilai lain dibaca sebagai heksadesimal 00-ff
          local v
          if arg == "0" or arg == "1" or arg:find("%.") then v = tonumber(arg)
          else local h = tonumber(arg, 16); v = h and (h / 255) end
          if v then st.ta = math.max(0, math.min(1, v)) end
          consumed = true
        elseif name == "w" then
          toks[#toks + 1] = { t = "w", n = tonumber(arg) or 1 }
          consumed = true
        elseif name == "speed" then
          st.speed = tonumber(arg) or 1
          if st.speed <= 0 then st.speed = 1 end
          consumed = true
        elseif name == "next" then
          toks[#toks + 1] = { t = "next" }
          consumed = true
        elseif name == "func" then
          toks[#toks + 1] = { t = "func", name = arg }
          consumed = true
        end
        if consumed then i = close + 1 end
      end
    end
    if not consumed then
      if ch == "\n" or ch == "\r" then
        toks[#toks + 1] = { t = "nl", font = st.font }
      elseif ch == "\t" then
        -- abaikan
      else
        -- dukung UTF-8 sederhana: ambil satu karakter utuh
        local b = ch:byte()
        local len = (b >= 240 and 4) or (b >= 224 and 3) or (b >= 192 and 2) or 1
        local c = str:sub(i, i + len - 1)
        toks[#toks + 1] = {
          t = "c", ch = c, font = st.font, color = st.color, instant = st.instant,
          novoice = st.novoice, voice = st.voice, speed = st.speed, ta = st.ta,
        }
        i = i + len - 1
      end
      i = i + 1
    end
  end
  return toks
end

local function glyphOf(tok)
  local d = tok.font
  if not d then return nil end
  return d.chars[tok.ch] or d.chars[tok.ch:upper()] or d.chars["?"]
end

local function layoutTokens(t, toks)
  local width = t._width or 99999
  local x, line = 0, 0
  local maxw = 0
  local lineW = {}
  local n = #toks
  local i = 1
  while i <= n do
    local tok = toks[i]
    if tok.t == "nl" then
      lineW[line] = x
      line = line + 1; x = 0
    elseif tok.t == "c" then
      -- awal kata? cek apakah kata ini muat di baris
      if tok.ch ~= " " and (i == 1 or (toks[i - 1].t == "c" and toks[i - 1].ch == " ")) and x > 0 then
        local w = 0
        local j = i
        while j <= n and toks[j].t == "c" and toks[j].ch ~= " " do
          local g = glyphOf(toks[j])
          if g then w = w + g.w + SPACING end
          j = j + 1
        end
        if x + w - SPACING > width then
          lineW[line] = x
          line = line + 1; x = 0
        end
      end
      local g = glyphOf(tok)
      tok.x, tok.line, tok.g = x, line, g
      if g then x = x + g.w + SPACING end
    end
    i = i + 1
  end
  lineW[line] = x
  for _, w in pairs(lineW) do if w > maxw then maxw = w end end
  t._textW = math.max(0, maxw - SPACING)
  t._lineCount = line + 1
end

local function loadLine(t, idx)
  t._lineIdx = idx
  local str = t._lines[idx] or ""
  t._tokens = parseLine(t, str)
  -- jika semua huruf punya alpha-tag yang sama (mis. teks diawali [alpha:0] lalu dimunculkan lewat
  -- text.alpha), tag diabaikan. Hanya tag campuran (efek karaoke) yang dipakai per huruf.
  do
    local first, mixed = nil, false
    for _, tok in ipairs(t._tokens) do
      if tok.t == "c" and tok.ch ~= " " then
        local v = tok.ta or 1
        if first == nil then first = v elseif v ~= first then mixed = true break end
      end
    end
    if not mixed then for _, tok in ipairs(t._tokens) do tok.ta = nil end end
  end
  layoutTokens(t, t._tokens)
  t._shown = 0          -- jumlah token yang sudah tampil
  t._timer = 0
  t._wait = 0
  t._lineDone = false
  t._voiceCd = 0
end

------------------------------------------------------------------ bubble
local bubbleCache = {}
local function bubbleDef(side)
  side = (side or "right"):lower()
  local c = bubbleCache[side]
  if c ~= nil then return c or nil end
  local path = A.find("sprite", "UI/SpeechBubbles/" .. side, { ".png" })
  if not path then bubbleCache[side] = false return nil end
  local img, w, h = A.image("UI/SpeechBubbles/" .. side)
  local xmlPath = (path:gsub("%.png$", ".xml"))
  local xml = love.filesystem.getInfo(xmlPath) and love.filesystem.read(xmlPath) or ""
  local bx, by, bz, bw = xml:match('<border x="(%d+)" y="(%d+)" z="(%d+)" w="(%d+)"')
  bx, by, bz, bw = tonumber(bx) or 8, tonumber(by) or 8, tonumber(bz) or 8, tonumber(bw) or 8
  local d = { img = img, w = w, h = h, l = bx, b = by, r = bz, t = bw }
  -- 9 quad (urutan: kiri-atas, atas, kanan-atas, kiri, tengah, kanan, kiri-bawah, bawah, kanan-bawah)
  local xs = { 0, d.l, w - d.r, w }
  local ys = { 0, d.t, h - d.b, h }
  d.quads = {}
  for row = 1, 3 do
    for col = 1, 3 do
      d.quads[#d.quads + 1] = love.graphics.newQuad(xs[col], ys[row], xs[col + 1] - xs[col], ys[row + 1] - ys[row], w, h)
    end
  end
  d.xs, d.ys = xs, ys
  bubbleCache[side] = d
  return d
end

local function drawBubble(t)
  local d = bubbleDef(t._bubbleSide)
  if not d then return end
  local lg = love.graphics
  local sx, sy = t.xscale, t.yscale
  local bh = t._bubbleH or 80
  -- area luar bubble (koordinat y-bawah-ke-atas)
  local left = t._lx - (d.l + 5) * sx
  local right = t._lx + (t._width and math.min(t._width, t._textW + 12) or t._textW) * sx + d.r * sx
  local top = t._ly + (d.t + 6) * sy
  local bottom = top - bh * sy - 6
  local W, H = right - left, top - bottom
  local midW, midH = W - (d.l + d.r), H - (d.t + d.b)
  if midW < 0 or midH < 0 then return end
  lg.setColor(1, 1, 1, t.alpha)
  local colX = { left, left + d.l, left + d.l + midW }
  local colW = { d.l, midW, d.r }
  local rowY = { top, top - d.t, top - d.t - midH }       -- y-atas tiap baris
  local rowH = { d.t, midH, d.b }
  local k = 1
  for row = 1, 3 do
    for col = 1, 3 do
      local qw = d.xs[col + 1] - d.xs[col]
      local qh = d.ys[row + 1] - d.ys[row]
      if qw > 0 and qh > 0 and colW[col] > 0 and rowH[row] > 0 then
        lg.draw(d.img, d.quads[k], colX[col], S.H - rowY[row], 0, colW[col] / qw, rowH[row] / qh)
      end
      k = k + 1
    end
  end
end

------------------------------------------------------------------ gambar
local function draw(t)
  if not t._active then return end
  local lg = love.graphics
  if t._bubble then drawBubble(t) end
  local a = t.alpha
  if a <= 0 then return end
  local toks = t._tokens
  local sx, sy = t.xscale, t.yscale
  local shown = t._shown
  local uc = t._userColor
  for i = 1, shown do
    local tok = toks[i]
    if tok.t == "c" and tok.g then
      local d, g = tok.font, tok.g
      local c = tok.color or uc or d.fcolor
      if not d.fcolor then d.fcolor = hexColor(d.color) or { 1, 1, 1, 1 } c = tok.color or uc or d.fcolor end
      local ls = d.linespacing
      local baseY = S.H - t._ly + tok.line * ls * sy + d.capH * sy      -- baseline (y-bawah)
      local drop = glyphDrop(d, tok.ch, g)
      local gy = baseY + drop * sy - g.h * sy
      lg.setColor(c[1], c[2], c[3], a * (c[4] or 1) * (tok.ta or 1))
      lg.draw(d.img, g.quad, t._lx + tok.x * sx, gy, 0, sx, sy)
    end
  end
end

------------------------------------------------------------------ update
local function advanceLine(t)
  if t._lineIdx < #t._lines then
    loadLine(t, t._lineIdx + 1)
    t._acc = 0
  else
    t._lineDone = true
    t._allDone = true
  end
end

local function finishLine(t)
  t._lineDone = true
  if t._lineIdx < #t._lines then
    if t.progressmode == "AUTO" then
      t._autoAdvance = true
      t._wait = 20
    end
  else
    t._allDone = true
  end
end

local function updateText(t)
  if not t._active or t._paused then return end
  if t._lineDone then
    if t._autoAdvance then
      if t._wait > 0 then t._wait = t._wait - 1 return end
      t._autoAdvance = false
      advanceLine(t)
    end
    return
  end
  if t._wait > 0 then t._wait = t._wait - 1 return end
  t._acc = (t._acc or 0) + 1
  local toks = t._tokens
  while true do
    local tok = toks[t._shown + 1]
    if not tok then finishLine(t) return end
    if tok.t == "w" then
      t._shown = t._shown + 1
      t._wait = tok.n
      return
    elseif tok.t == "next" then
      t._shown = t._shown + 1
      advanceLine(t)
      return
    elseif tok.t == "func" then
      t._shown = t._shown + 1
      local env = t._env
      local f = env and env[tok.name]
      if type(f) == "function" then
        local ok, err = pcall(f)
        if not ok then U.log("Error [func:" .. tostring(tok.name) .. "]:", err) end
      end
    elseif tok.t == "nl" then
      t._shown = t._shown + 1
    else
      local need = tok.instant and 0 or (FRAMES_PER_CHAR / (tok.speed or 1))
      if t._acc < need then return end
      t._acc = t._acc - need
      t._shown = t._shown + 1
      if not tok.instant and tok.ch ~= " " and not tok.novoice and T.audio then
        local v = tok.voice or (tok.font and tok.font.voice)
        if v and v ~= "" then T.audio.playVoice(v) end
      end
    end
  end
end

function T.update()
  local list = T.list
  for i = #list, 1, -1 do
    local t = list[i]
    if not t._active then table.remove(list, i) else updateText(t) end
  end
end

------------------------------------------------------------------ API objek
local function toLines(text)
  if type(text) == "table" then
    local r = {}
    for i = 1, #text do r[i] = tostring(text[i]) end
    if #r == 0 then r[1] = "" end
    return r
  end
  return { tostring(text or "") }
end

function Methods.SetText(t, text, color)
  t._lines = toLines(text)
  t._allDone = false
  t._autoAdvance = false
  t._acc = 0
  loadLine(t, 1)
end
function Methods.SetFont(t, name)
  t._fontName = name
  local idx = t._lineIdx or 1
  local shown = t._shown or 0
  loadLine(t, idx)
  t._shown = math.min(shown, #t._tokens)
end
function Methods.SetVoice(t, name) end
function Methods.SetPause(t, v) t._paused = (v ~= false) end
function Methods.SetEffect() end
function Methods.Scale(t, x, y) t.xscale, t.yscale = x or 1, y or x or 1 end
function Methods.MoveTo(t, x, y) t._lx, t._ly = x, y end
function Methods.Move(t, dx, dy) t._lx = t._lx + dx; t._ly = t._ly + dy end
function Methods.MoveToAbs(t, x, y) t._lx, t._ly = x, y end
function Methods.SetParent() end
function Methods.HideBubble(t) t._bubble = false end
function Methods.ShowBubble(t, side) t._bubble = true; t._bubbleSide = side or t._bubbleSide or "right" end
function Methods.SetAnchor() end
function Methods.SetPivot() end
function Methods.NextLine(t) advanceLine(t) end
function Methods.SkipLine(t) t._shown = #t._tokens; t._wait = 0; finishLine(t) end
function Methods.GetTextWidth(t) return t._textW end
function Methods.GetTextHeight(t)
  local d = A.fontDef(t._fontName)
  return (t._lineCount or 1) * (d and d.linespacing or 20)
end
function Methods.Remove(t)
  t._active = false
  local c = S._container(t)
  for i = #c, 1, -1 do if c[i] == t then table.remove(c, i) break end end
end
function Methods.SetVar(t, k, v) t._vars[k] = v end
function Methods.GetVar(t, k) return t._vars[k] end

function Getters.x(t) return t._lx end
function Getters.y(t) return t._ly end
function Getters.absx(t) return t._lx end
function Getters.absy(t) return t._ly end
function Getters.isactive(t) return t._active end
function Getters.layer(t) return t._layerObj.name end
function Getters.color(t) return t._userColor or { 1, 1, 1 } end
function Getters.allLinesComplete(t) return t._allDone or false end
function Getters.lineComplete(t) return t._lineDone or false end
function Getters.currentLine(t) return t._lineIdx end
function Getters.lineCount(t) return #t._lines end
function Getters.width(t) return t._textW * t.xscale end
function Getters.height(t) return Methods.GetTextHeight(t) * t.yscale end

function Setters.x(t, v) t._lx = v end
function Setters.y(t, v) t._ly = v end
function Setters.absx(t, v) t._lx = v end
function Setters.absy(t, v) t._ly = v end
function Setters.color(t, v)
  if type(v) == "table" then t._userColor = { v[1] or 1, v[2] or 1, v[3] or 1, v[4] or 1 } else t._userColor = nil end
end
function Setters.color32(t, v)
  t._userColor = { (v[1] or 255) / 255, (v[2] or 255) / 255, (v[3] or 255) / 255, (v[4] or 255) / 255 }
end
function Setters.layer(t, name)
  local L = S.getLayer(name)
  local c = S._container(t)
  for i = #c, 1, -1 do if c[i] == t then table.remove(c, i) break end end
  t._layerObj = L
  L.items[#L.items + 1] = t
end
function Setters.isactive() end

local TextMT = U.makeClass(Methods, Getters, Setters)

function T.create(text, pos, width, layerName, bubbleH, env)
  local t = setmetatable({}, TextMT)
  rawset(t, "_kind", "text")
  rawset(t, "_active", true)
  rawset(t, "_vars", {})
  rawset(t, "_children", {})
  rawset(t, "_draw", draw)
  rawset(t, "_env", env)
  rawset(t, "_fontName", "uidialog")
  rawset(t, "_lx", (pos and pos[1]) or 0)
  rawset(t, "_ly", (pos and pos[2]) or 0)
  rawset(t, "_width", width or 99999)
  rawset(t, "xscale", 1); rawset(t, "yscale", 1)
  rawset(t, "alpha", 1)
  rawset(t, "rotation", 0)
  rawset(t, "progressmode", "AUTO")
  if bubbleH then
    rawset(t, "_bubble", true); rawset(t, "_bubbleH", bubbleH); rawset(t, "_bubbleSide", "right")
  end
  local L = S.getLayer(layerName)
  rawset(t, "_layerObj", L)
  L.items[#L.items + 1] = t
  t._lines = toLines(text)
  t._allDone = false
  loadLine(t, 1)
  T.list[#T.list + 1] = t
  return t
end

function T.reset() T.list = {} end

return T
