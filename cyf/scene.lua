-- Scene graph: layer + sprite (meniru LuaSpriteController milik CYF).
-- Koordinat: 640x480, titik (0,0) di kiri-bawah, sumbu Y ke atas (seperti CYF).
local U = require("cyf.util")
local A = require("cyf.assets")

local S = {}
S.W, S.H = 640, 480
S.layers = {}
S.byName = {}
S.animating = {}
S.hooks = {}          -- hooks.arena(), hooks.player() diisi modul world

local rad, cos, sin = math.rad, math.cos, math.sin

------------------------------------------------------------------ layers
local function addLayer(name, index, kind)
  local L = { name = name, items = {}, kind = kind }
  table.insert(S.layers, index or (#S.layers + 1), L)
  if not kind then S.byName[name:lower()] = L end
  return L
end

function S.reset()
  S.layers, S.byName, S.animating = {}, {}, {}
  for _, n in ipairs({ "Bottom", "Background", "BelowUI", "BelowArena" }) do addLayer(n) end
  addLayer("@arena", nil, "arena")
  addLayer("BelowPlayer")
  addLayer("@player", nil, "player")
  for _, n in ipairs({ "BelowBullet", "Bullet", "Top" }) do addLayer(n) end
end

local function layerIndex(L)
  for i, l in ipairs(S.layers) do if l == L then return i end end
end

function S.createLayer(name, relative, before)
  if S.byName[name:lower()] then return S.byName[name:lower()] end
  local R = S.byName[(relative or "Top"):lower()] or S.layers[#S.layers]
  local idx = layerIndex(R) or #S.layers
  if not before then idx = idx + 1 end
  return addLayer(name, idx)
end

function S.getLayer(name)
  local L = name and S.byName[name:lower()]
  if not L then
    if name then
      U.warnOnce("layer:" .. name, "Layer belum ada, dibuat otomatis:", name)
      L = addLayer(name, #S.layers + 1)
    else
      L = S.byName["belowarena"]
    end
  end
  return L
end

------------------------------------------------------------------ util list
local function removeFrom(list, item)
  for i = #list, 1, -1 do
    if list[i] == item then table.remove(list, i) return true end
  end
  return false
end

local function indexIn(list, item)
  for i = 1, #list do if list[i] == item then return i end end
end

-- daftar tempat sprite berada (layer.items atau parent._children)
local function container(s)
  if s._parent then return s._parent._children end
  return s._layerObj.items
end
S._container = container

------------------------------------------------------------------ transform
local function worldTransform(s)
  local p = s._parent
  if not p then return s._lx, s._ly, s.rotation or 0 end
  local px, py, pr = worldTransform(p)
  local r = rad(pr)
  local c, sn = cos(r), sin(r)
  return px + s._lx * c - s._ly * sn, py + s._lx * sn + s._ly * c, pr + (s.rotation or 0)
end
S.worldTransform = worldTransform

------------------------------------------------------------------ Sprite
local Methods, Getters, Setters = {}, {}, {}

local function setImage(s, name)
  s._name = name
  s._img, s._iw, s._ih = A.image(name)
end

function Methods.Set(s, name)
  setImage(s, name)
  s._anim = nil
  S.animating[s] = nil
end
function Methods.Scale(s, x, y) s.xscale, s.yscale = x or 1, y or x or 1 end
function Methods.Move(s, dx, dy) s._lx = s._lx + (dx or 0); s._ly = s._ly + (dy or 0) end
function Methods.MoveTo(s, x, y) s._lx, s._ly = x or 0, y or 0 end
function Methods.MoveToAbs(s, x, y)
  local p = s._parent
  if not p then s._lx, s._ly = x, y return end
  local px, py, pr = worldTransform(p)
  local r = rad(-pr)
  local dx, dy = x - px, y - py
  s._lx = dx * cos(r) - dy * sin(r)
  s._ly = dx * sin(r) + dy * cos(r)
end
function Methods.SetPivot(s, x, y) s._px, s._py = x or 0.5, y or 0.5 end
function Methods.SetAnchor(s) end

local function detach(s)
  removeFrom(container(s), s)
end

function Methods.SetParent(s, p)
  if p == nil or p == s then return end
  if type(p) == "table" and p._bullet and not p._isSprite then p = p.sprite end
  -- CYF (Unity SetParent dengan worldPositionStays = true): posisi & rotasi di layar dipertahankan
  local wx, wy, wr = worldTransform(s)
  detach(s)
  s._parent = p
  s._layerObj = p._layerObj
  p._children[#p._children + 1] = s
  local _, _, pr = worldTransform(p)
  s.rotation = wr - pr
  Methods.MoveToAbs(s, wx, wy)
end

function Methods.SendToTop(s)
  local c = container(s)
  removeFrom(c, s); c[#c + 1] = s
end
function Methods.SendToBottom(s)
  local c = container(s)
  removeFrom(c, s); table.insert(c, 1, s)
end
function Methods.MoveBelow(s, other)
  if type(other) == "table" and other._bullet and not other._isSprite then other = other.sprite end
  local c = container(s)
  if container(other) ~= c then return end
  removeFrom(c, s)
  local i = indexIn(c, other) or (#c + 1)
  table.insert(c, i, s)
end
function Methods.MoveAbove(s, other)
  if type(other) == "table" and other._bullet and not other._isSprite then other = other.sprite end
  local c = container(s)
  if container(other) ~= c then return end
  removeFrom(c, s)
  local i = (indexIn(c, other) or #c) + 1
  table.insert(c, i, s)
end

function Methods.Remove(s)
  if not s._active then return end
  s._active = false
  S.animating[s] = nil
  detach(s)
  local kids = s._children
  s._children = {}
  for i = 1, #kids do
    local ch = kids[i]   -- anak ikut hilang (di Unity anak dihancurkan bersama induknya)
    if ch._active then
      ch._parent = nil
      ch._layerObj = ch._layerObj or s._layerObj
      ch._active = false
      S.animating[ch] = nil
      local grand = ch._children
      ch._children = {}
      for j = 1, #grand do grand[j]._parent = nil; grand[j]._active = false end
      if ch._onRemove then ch._onRemove(ch) end
    end
  end
  if s._onRemove then s._onRemove(s) end
end

function Methods.Mask(s, mode)
  mode = tostring(mode or "box"):lower()
  if mode == "off" or mode == "none" then s._mask = nil return end
  s._mask = mode
end

function Methods.SetVar(s, k, v) s._vars[k] = v end
function Methods.GetVar(s, k) return s._vars[k] end

function Methods.SetAnimation(s, frames, period, prefix)
  if type(frames) ~= "table" or #frames == 0 then return end
  s._anim = { frames = frames, period = period or (1 / 30), prefix = prefix or "", t = 0, i = 1, done = false }
  s.animcomplete = false
  setImage(s, s._anim.prefix .. tostring(frames[1]))
  S.animating[s] = true
end
function Methods.StopAnimation(s)
  s._anim = nil
  S.animating[s] = nil
end

-- getters
function Getters.x(s) return s._lx end
function Getters.y(s) return s._ly end
function Getters.absx(s) local x = worldTransform(s) return x end
function Getters.absy(s) local _, y = worldTransform(s) return y end
function Getters.width(s) return (s._iw or 0) * math.abs(s.xscale) end
function Getters.height(s) return (s._ih or 0) * math.abs(s.yscale) end
function Getters.layer(s) return s._layerObj.name end
function Getters.isactive(s) return s._active end
function Getters.spritename(s) return s._name end
function Getters.currentframe(s) return s._anim and s._anim.i or 1 end
function Getters.color32(s)
  local c = s.color
  return { (c[1] or 1) * 255, (c[2] or 1) * 255, (c[3] or 1) * 255, (c[4] or 1) * 255 }
end
function Getters.alpha32(s) return (s.alpha or 1) * 255 end

-- setters
function Setters.x(s, v) s._lx = v end
function Setters.y(s, v) s._ly = v end
function Setters.absx(s, v) local _, y = worldTransform(s) Methods.MoveToAbs(s, v, y) end
function Setters.absy(s, v) local x = worldTransform(s) Methods.MoveToAbs(s, x, v) end
function Setters.layer(s, name)
  if s._parent then return end
  local L = S.getLayer(name)
  if L == s._layerObj then return end
  detach(s)
  s._layerObj = L
  L.items[#L.items + 1] = s
end
function Setters.color32(s, v)
  s.color = { (v[1] or 255) / 255, (v[2] or 255) / 255, (v[3] or 255) / 255, (v[4] or 255) / 255 }
end
function Setters.alpha32(s, v) s.alpha = v / 255 end
function Setters.isactive() end
function Setters.width(s, v) if s._iw and s._iw > 0 then s.xscale = v / s._iw end end
function Setters.height(s, v) if s._ih and s._ih > 0 then s.yscale = v / s._ih end end

local SpriteMT = U.makeClass(Methods, Getters, Setters)
S.SpriteMT = SpriteMT
S.SpriteMethods = Methods

function S.newSprite(name, layerName, noRegister)
  local s = setmetatable({}, SpriteMT)
  rawset(s, "_kind", "sprite")
  rawset(s, "_isSprite", true)
  rawset(s, "_lx", 0); rawset(s, "_ly", 0)
  rawset(s, "_px", 0.5); rawset(s, "_py", 0.5)
  rawset(s, "_children", {})
  rawset(s, "_active", true)
  rawset(s, "_vars", {})
  rawset(s, "xscale", 1); rawset(s, "yscale", 1)
  rawset(s, "rotation", 0)
  rawset(s, "alpha", 1)
  rawset(s, "color", { 1, 1, 1 })
  setImage(s, name)
  local L = S.getLayer(layerName)
  rawset(s, "_layerObj", L)
  L.items[#L.items + 1] = s
  return s
end

------------------------------------------------------------------ update (animasi)
function S.update(dt)
  for s in pairs(S.animating) do
    local a = s._anim
    if not a or not s._active then
      S.animating[s] = nil
    elseif not a.done then
      a.t = a.t + dt
      local period = a.period
      if period <= 0 then period = 1 / 60 end
      while a.t >= period and not a.done do
        a.t = a.t - period
        a.i = a.i + 1
        if a.i > #a.frames then
          local mode = (s.loopmode or "LOOP"):upper()
          if mode == "LOOP" then
            a.i = 1
          else
            a.i = #a.frames
            a.done = true
            s.animcomplete = true
            if mode == "ONESHOTEMPTY" then setImage(s, "empty") end
            break
          end
        end
        setImage(s, a.prefix .. tostring(a.frames[a.i]))
      end
    end
  end
end

------------------------------------------------------------------ gambar
local lg = love and love.graphics
local discardShader

local function getDiscardShader()
  if not discardShader then
    discardShader = lg.newShader([[
      vec4 effect(vec4 color, Image tex, vec2 uv, vec2 sc) {
        if (Texel(tex, uv).a < 0.5) discard;
        return color;
      }]])
  end
  return discardShader
end

local function drawSelf(s, wx, wy, wrot)
  local a = s.alpha
  if a <= 0 or not s._img then return end
  local c = s.color
  lg.setColor(c[1] or 1, c[2] or 1, c[3] or 1, a * (c[4] or 1))
  lg.draw(s._img, wx, S.H - wy, -rad(wrot), s.xscale, s.yscale, s._px * s._iw, (1 - s._py) * s._ih)
end

local drawTree

local function drawChildren(s)
  local ch = s._children
  local n = #ch
  for i = 1, n do
    local c = ch[i]
    if c._active then drawTree(c) end
  end
end

drawTree = function(s)
  if s._kind == "text" then
    s._draw(s)
    return
  end
  local wx, wy, wr = worldTransform(s)
  local mode = s._mask
  if mode then
    -- stencil / invertedstencil: sprite mask tidak digambar. box / sprite / inverted*: mask tetap terlihat.
    local inverted = mode:find("inverted", 1, true) ~= nil
    local hidden = (mode == "stencil" or mode == "invertedstencil")
    local box = mode:find("box", 1, true) ~= nil
    if not hidden then drawSelf(s, wx, wy, wr) end
    lg.stencil(function()
      lg.setColor(1, 1, 1, 1)
      if box then
        lg.push()
        lg.translate(wx, S.H - wy)
        lg.rotate(-rad(wr))
        local w, h = s._iw * s.xscale, s._ih * s.yscale
        lg.rectangle("fill", -s._px * w, -(1 - s._py) * h, w, h)
        lg.pop()
      else
        lg.setShader(getDiscardShader())
        lg.draw(s._img, wx, S.H - wy, -rad(wr), s.xscale, s.yscale, s._px * s._iw, (1 - s._py) * s._ih)
        lg.setShader()
      end
    end, "replace", 1, false)
    lg.setStencilTest(inverted and "equal" or "greater", 0)
    drawChildren(s)
    lg.setStencilTest()
  else
    drawSelf(s, wx, wy, wr)
    drawChildren(s)
  end
end
S.drawTree = drawTree

function S.draw()
  for _, L in ipairs(S.layers) do
    if L.kind == "arena" then
      if S.hooks.arena then S.hooks.arena() end
    elseif L.kind == "player" then
      if S.hooks.player then S.hooks.player() end
    else
      local items = L.items
      for i = 1, #items do
        local it = items[i]
        if it._active then drawTree(it) end
      end
    end
  end
end

-- hapus semua sprite (restart)
function S.clearAll()
  S.reset()
end

S.reset()
return S
