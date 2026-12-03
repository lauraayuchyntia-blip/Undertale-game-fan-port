-- Dunia pertarungan: Arena, Player (soul), Projectile, kamera, getar layar, shader layar, tabrakan.
local U = require("cyf.util")
local A = require("cyf.assets")
local S = require("cyf.scene")

local W = {}
W.time = 0
W.dt = 1 / 60
W.waveTime = 0
W.frame = 0
W.ppGlobal = false
W.hitboxScale = 1       -- bisa diubah di Pengaturan
W.settings = nil        -- diisi engine
W.callbacks = {}        -- onHit(bullet), onDeath(), playSound(name)
W.bullets = {}
W.input = nil           -- diisi engine (modul input)

local rad, cos, sin, abs, floor = math.rad, math.cos, math.sin, math.abs, math.floor

------------------------------------------------------------------ Arena
local arena = {}
W.arenaState = arena

local function arenaReset()
  arena.x, arena.y, arena.w, arena.h = 320, 90, 565, 130
  arena.cx, arena.cy, arena.cw, arena.ch = 320, 90, 565, 130
  arena.movePlayer = true
  arena.hidden = false
end
arenaReset()

local function arenaCenter()
  return arena.cx, arena.cy + arena.ch / 2
end
W.arenaCenter = arenaCenter

local ArenaM, ArenaG, ArenaS = {}, {}, {}

local function clampPlayerToArena()
  local P = W.player
  if not P then return end
  local hx, hy = arena.cw / 2 - 8, 0
  local ax, ay = P.sprite._lx, P.sprite._ly
  local minx, maxx = arena.cx - arena.cw / 2 + 8, arena.cx + arena.cw / 2 - 8
  local miny, maxy = arena.cy + 8, arena.cy + arena.ch - 8
  if maxx < minx then local m = (minx + maxx) / 2 minx, maxx = m, m end
  if maxy < miny then local m = (miny + maxy) / 2 miny, maxy = m, m end
  P.sprite._lx = U.clamp(ax, minx, maxx)
  P.sprite._ly = U.clamp(ay, miny, maxy)
end
W.clampPlayerToArena = clampPlayerToArena

function ArenaM.ResizeImmediate(_, w, h, shiftPlayer)
  arena.w, arena.h = w, h
  arena.cw, arena.ch = w, h
  if shiftPlayer ~= false then clampPlayerToArena() end
end
function ArenaM.Resize(_, w, h) arena.w, arena.h = w, h end
function ArenaM.MoveTo(_, x, y, movePlayer, immediate)
  local dx, dy = x - arena.cx, y - arena.cy
  arena.x, arena.y = x, y
  arena.movePlayer = (movePlayer ~= false)
  if immediate then
    arena.cx, arena.cy = x, y
    if arena.movePlayer and W.player then
      W.player.sprite._lx = W.player.sprite._lx + dx
      W.player.sprite._ly = W.player.sprite._ly + dy
    end
  end
end
function ArenaM.Move(_, dx, dy, movePlayer, immediate)
  ArenaM.MoveTo(_, arena.x + dx, arena.y + dy, movePlayer, immediate)
end
function ArenaM.MoveToAndResize(_, x, y, w, h, movePlayer, immediate)
  ArenaM.MoveTo(_, x, y, movePlayer, immediate)
  if immediate then ArenaM.ResizeImmediate(_, w, h, movePlayer) else ArenaM.Resize(_, w, h) end
end
ArenaM.MoveAndResize = function(_, dx, dy, dw, dh, movePlayer, immediate)
  ArenaM.MoveToAndResize(_, arena.x + dx, arena.y + dy, arena.w + dw, arena.h + dh, movePlayer, immediate)
end
function ArenaM.Hide(_, v) arena.hidden = (v ~= false) end
function ArenaM.Show() arena.hidden = false end

function ArenaG.x() return arena.x end
function ArenaG.y() return arena.y end
function ArenaG.width() return arena.w end
function ArenaG.height() return arena.h end
function ArenaG.currentx() return arena.cx end
function ArenaG.currenty() return arena.cy end
function ArenaG.currentwidth() return arena.cw end
function ArenaG.currentheight() return arena.ch end
function ArenaG.isResizing() return arena.cw ~= arena.w or arena.ch ~= arena.h end
function ArenaG.isMoving() return arena.cx ~= arena.x or arena.cy ~= arena.y end
function ArenaG.isModifying() return ArenaG.isResizing() or ArenaG.isMoving() end
function ArenaG.hidden() return arena.hidden end

W.Arena = setmetatable({}, U.makeClass(ArenaM, ArenaG, ArenaS))

local function moveToward(cur, target, step)
  if cur < target then return math.min(cur + step, target) end
  return math.max(cur - step, target)
end

local function updateArena()
  local ox, oy = arena.cx, arena.cy
  arena.cw = moveToward(arena.cw, arena.w, 5)
  arena.ch = moveToward(arena.ch, arena.h, 5)
  arena.cx = moveToward(arena.cx, arena.x, 6)
  arena.cy = moveToward(arena.cy, arena.y, 6)
  if (ox ~= arena.cx or oy ~= arena.cy) and arena.movePlayer and W.player then
    W.player.sprite._lx = W.player.sprite._lx + (arena.cx - ox)
    W.player.sprite._ly = W.player.sprite._ly + (arena.cy - oy)
  end
end

local function drawArena()
  if arena.hidden then return end
  local lg = love.graphics
  local x0 = arena.cx - arena.cw / 2
  local y0 = S.H - (arena.cy + arena.ch)
  lg.setColor(1, 1, 1, 1)
  lg.rectangle("fill", x0 - 5, y0 - 5, arena.cw + 10, arena.ch + 10)
  lg.setColor(0, 0, 0, 1)
  lg.rectangle("fill", x0, y0, arena.cw, arena.ch)
end

------------------------------------------------------------------ Player
local P = { hp = 20, lv = 1, name = "Chara", maxhp = 20, def = 0, override = false,
            ishurting = false, hurtLeft = 0, speed = 3 }
W.player = P
local PlayerM, PlayerG, PlayerS = {}, {}, {}

local function initPlayer()
  P.hp, P.lv, P.name, P.maxhp, P.override = 20, 1, "Chara", 20, false
  P.ishurting, P.hurtLeft = false, 0
  local spr = S.newSprite("ut-heart", "Top")
  -- soul tidak berada di layer biasa (digambar lewat hook @player)
  local c = S._container(spr)
  for i = #c, 1, -1 do if c[i] == spr then table.remove(c, i) end end
  spr.color = { 1, 0, 0 }
  spr._lx, spr._ly = 320, 160
  P.sprite = spr
  P.heartPoints = nil
end

local function playerWorldXY() return P.sprite._lx, P.sprite._ly end

function PlayerM.MoveTo(_, x, y, ignoreWalls)
  local cx, cy = arenaCenter()
  P.sprite._lx, P.sprite._ly = cx + x, cy + y
  if not ignoreWalls then clampPlayerToArena() end
end
function PlayerM.MoveToAbs(_, x, y, ignoreWalls)
  P.sprite._lx, P.sprite._ly = x, y
  if not ignoreWalls then clampPlayerToArena() end
end
function PlayerM.Move(_, dx, dy, ignoreWalls)
  P.sprite._lx, P.sprite._ly = P.sprite._lx + dx, P.sprite._ly + dy
  if not ignoreWalls then clampPlayerToArena() end
end
function PlayerM.SetControlOverride(_, v) P.override = (v ~= false) end
function PlayerM.Hurt(_, dmg, invul, ignoreDef, playSound)
  dmg = dmg or 1
  invul = invul or 1.7
  if dmg > 0 then
    P.hp = P.hp - dmg
    if playSound ~= false and W.callbacks.playSound then W.callbacks.playSound("hurtsound") end
  end
  P.ishurting = true
  P.hurtLeft = math.max(1, floor(invul * 60 + 0.5))
  if P.hp <= 0 and W.callbacks.onDeath then W.callbacks.onDeath() end
end
PlayerM.hurt = PlayerM.Hurt
function PlayerM.Heal(_, n)
  P.hp = math.min(P.hp + (n or 0), math.max(P.maxhp, P.hp))
end
function PlayerM.ForceHP(_, v) P.hp = v end
function PlayerM.setMaxHPShift(_, shift)
  P.maxhp = P.maxhp + (shift or 0)
end
PlayerM.SetMaxHPShift = PlayerM.setMaxHPShift
function PlayerM.ResetHP() P.hp = P.maxhp end

function PlayerG.x() local cx = arenaCenter() return P.sprite._lx - cx end
function PlayerG.y() local _, cy = arenaCenter() return P.sprite._ly - cy end
function PlayerG.absx() return P.sprite._lx end
function PlayerG.absy() return P.sprite._ly end
function PlayerG.ishurting() return P.ishurting end
function PlayerG.hp() return P.hp end
function PlayerG.lv() return P.lv end
function PlayerG.name() return P.name end
function PlayerG.maxhp() return P.maxhp end
function PlayerG.sprite() return P.sprite end
function PlayerG.def() return P.def end

function PlayerS.x(_, v) local cx = arenaCenter() P.sprite._lx = cx + v; clampPlayerToArena() end
function PlayerS.y(_, v) local _, cy = arenaCenter() P.sprite._ly = cy + v; clampPlayerToArena() end
function PlayerS.absx(_, v) P.sprite._lx = v end
function PlayerS.absy(_, v) P.sprite._ly = v end
function PlayerS.hp(_, v) P.hp = v end
function PlayerS.lv(_, v) P.lv = v end
function PlayerS.name(_, v) P.name = v end
function PlayerS.maxhp(_, v) P.maxhp = v end
function PlayerS.def(_, v) P.def = v end
function PlayerS.ishurting() end
function PlayerS.sprite() end

local PlayerProxy = setmetatable({}, U.makeClass(PlayerM, PlayerG, PlayerS))
W.Player = PlayerProxy

local function drawPlayer()
  if P.sprite._active then S.drawTree(P.sprite) end
end

local function updatePlayer()
  if P.hurtLeft > 0 then
    P.hurtLeft = P.hurtLeft - 1
    if P.hurtLeft <= 0 then P.ishurting = false end
  end
  if not P.override and W.input then
    local I = W.input
    local dx = (I.pressed("Right") and 1 or 0) - (I.pressed("Left") and 1 or 0)
    local dy = (I.pressed("Up") and 1 or 0) - (I.pressed("Down") and 1 or 0)
    if dx ~= 0 or dy ~= 0 then
      local sp = P.speed * (I.pressed("Cancel") and 0.5 or 1)
      if dx ~= 0 and dy ~= 0 then sp = sp * 0.7071 end
      P.sprite._lx = P.sprite._lx + dx * sp
      P.sprite._ly = P.sprite._ly + dy * sp
      clampPlayerToArena()
    end
  end
end

------------------------------------------------------------------ Projectile
local BulletM, BulletG, BulletS = {}, {}, {}

function BulletM.MoveTo(b, x, y)
  local s = b.sprite
  if s._parent then s._lx, s._ly = x, y
  else local cx, cy = arenaCenter() s._lx, s._ly = cx + x, cy + y end
end
function BulletM.Move(b, dx, dy)
  local s = b.sprite
  s._lx, s._ly = s._lx + dx, s._ly + dy
end
function BulletM.MoveToAbs(b, x, y) b.sprite.MoveToAbs(x, y) end
function BulletM.Remove(b)
  b.sprite.Remove()
end
function BulletM.SetVar(b, k, v) b._vars[k] = v end
function BulletM.GetVar(b, k) return b._vars[k] end
function BulletM.SendToTop(b) b.sprite.SendToTop() end
function BulletM.SendToBottom(b) b.sprite.SendToBottom() end

function BulletG.x(b)
  local s = b.sprite
  if s._parent then return s._lx end
  local cx = arenaCenter()
  return s._lx - cx
end
function BulletG.y(b)
  local s = b.sprite
  if s._parent then return s._ly end
  local _, cy = arenaCenter()
  return s._ly - cy
end
function BulletG.absx(b) return b.sprite.absx end
function BulletG.absy(b) return b.sprite.absy end
function BulletG.isactive(b) return b.sprite._active end
function BulletG.layer(b) return b.sprite.layer end

function BulletS.x(b, v) BulletM.MoveTo(b, v, BulletG.y(b)) end
function BulletS.y(b, v) BulletM.MoveTo(b, BulletG.x(b), v) end
function BulletS.layer(b, v) b.sprite.layer = v end
function BulletS.isactive() end
function BulletS.absx(b, v) b.sprite.absx = v end
function BulletS.absy(b, v) b.sprite.absy = v end

local BulletMT = U.makeClass(BulletM, BulletG, BulletS)

function W.createProjectile(spriteName, x, y, layerName)
  local spr = S.newSprite(spriteName, layerName or "Bullet")
  local b = setmetatable({}, BulletMT)
  rawset(b, "_bullet", true)
  rawset(b, "_vars", {})
  rawset(b, "sprite", spr)
  spr._bullet = b
  local cx, cy = arenaCenter()
  spr._lx, spr._ly = cx + (x or 0), cy + (y or 0)
  W.bullets[#W.bullets + 1] = b
  return b
end

function W.createProjectileAbs(spriteName, x, y, layerName)
  local b = W.createProjectile(spriteName, 0, 0, layerName)
  b.sprite._lx, b.sprite._ly = x or 0, y or 0
  return b
end

------------------------------------------------------------------ Tabrakan
local function heartPoints()
  if P.heartPoints then return P.heartPoints end
  local pts = {}
  local d = A.imageData("ut-heart")
  if d then
    local w, h = d:getDimensions()
    for y = 0, h - 1, 2 do
      for x = 0, w - 1, 2 do
        local _, _, _, a = d:getPixel(x, y)
        if a > 0.5 then pts[#pts + 1] = { x + 0.5 - w / 2, h / 2 - (y + 0.5) } end
      end
    end
  end
  if #pts == 0 then pts = { { 0, 0 } } end
  P.heartPoints = pts
  return pts
end

-- cek apakah titik dunia (px,py) menyentuh piksel bukan-transparan sprite s
local function spriteContains(s, wx, wy, wr, px, py, data)
  local dx, dy = px - wx, py - wy
  local r = rad(-wr)
  local c, sn = cos(r), sin(r)
  local lx = dx * c - dy * sn
  local ly = dx * sn + dy * c
  local xs, ys = s.xscale, s.yscale
  if xs == 0 or ys == 0 then return false end
  local u = lx / xs + s._px * s._iw
  local v = (1 - s._py) * s._ih - ly / ys
  if u < 0 or v < 0 or u >= s._iw or v >= s._ih then return false end
  if not data then return true end
  local _, _, _, a = data:getPixel(floor(u), floor(v))
  return a > 0.1
end

local function bulletHits(b)
  local s = b.sprite
  if not s._active or not s._img then return false end
  local wx, wy, wr = S.worldTransform(s)
  local px, py = P.sprite._lx, P.sprite._ly
  local w, h = s._iw * abs(s.xscale), s._ih * abs(s.yscale)
  -- cek kasar: lingkaran pembatas
  local reach = (w + h) -- longgar
  if abs(px - wx) > reach + 12 and abs(py - wy) > reach + 12 then return false end
  local pp = b.ppcollision
  if pp == nil then pp = W.ppGlobal end
  local hb = 6 * W.hitboxScale
  if pp then
    local data = A.imageData(s._name)
    if data then
      local pts = heartPoints()
      local sc = W.hitboxScale
      for i = 1, #pts do
        local q = pts[i]
        if spriteContains(s, wx, wy, wr, px + q[1] * sc, py + q[2] * sc, data) then return true end
      end
      return false
    end
  end
  -- kotak lawan kotak (bullet boleh terputar)
  local dx, dy = px - wx, py - wy
  local r = rad(-wr)
  local c, sn = cos(r), sin(r)
  local lx = dx * c - dy * sn
  local ly = dx * sn + dy * c
  local ex = hb * (abs(c) + abs(sn))
  local ey = hb * (abs(c) + abs(sn))
  local left = -s._px * w
  local right = (1 - s._px) * w
  local bottom = -s._py * h
  local top = (1 - s._py) * h
  return (lx + ex >= left) and (lx - ex <= right) and (ly + ey >= bottom) and (ly - ey <= top)
end

local function checkCollisions()
  if P.ishurting or not P.sprite._active then return end
  local list = W.bullets
  for i = 1, #list do
    local b = list[i]
    if b.sprite._active and bulletHits(b) then
      if W.callbacks.onHit then W.callbacks.onHit(b) end
      if P.ishurting then return end
    end
  end
end

local function compactBullets()
  local list = W.bullets
  local j = 0
  for i = 1, #list do
    local b = list[i]
    if b.sprite._active then j = j + 1; list[j] = b end
  end
  for i = #list, j + 1, -1 do list[i] = nil end
end

function W.removeAllBullets()
  for i = #W.bullets, 1, -1 do
    local b = W.bullets[i]
    if b.sprite._active then b.sprite.Remove() end
  end
  W.bullets = {}
end

------------------------------------------------------------------ Kamera, getar, shader
local cam = { x = 0, y = 0 }
local shake = { left = 0, total = 0, intensity = 0, decrease = true }
local sh = { name = nil, shader = nil, floats = {}, active = false }

local MiscM, MiscG, MiscS = {}, {}, {}
function MiscM.ShakeScreen(_, dur, intensity, decrease)
  shake.left, shake.total = dur or 20, dur or 20
  shake.intensity = intensity or 3
  shake.decrease = (decrease ~= false)
end
function MiscM.StopShake() shake.left = 0 end
function MiscM.MoveCamera(_, dx, dy) cam.x, cam.y = cam.x + (dx or 0), cam.y + (dy or 0) end
function MiscM.MoveCameraTo(_, x, y) cam.x, cam.y = x or 0, y or 0 end
function MiscM.ResetCamera() cam.x, cam.y = 0, 0 end
function MiscM.SetWindowName() end
function MiscM.ResizeWindow() end
function MiscM.MoveWindow() end
function MiscM.ScreenToWorld() end
function MiscM.DestroyWindow() end
function MiscM.OpenURL() end
function MiscM.Quit() if W.callbacks.quit then W.callbacks.quit() end end
function MiscG.cameraX() return cam.x end
function MiscG.cameraY() return cam.y end
function MiscG.WindowWidth() return 640 end
function MiscG.WindowHeight() return 480 end
function MiscG.ScreenWidth() return 640 end
function MiscG.ScreenHeight() return 480 end
function MiscG.WindowName() return "Create Your Frisk" end
function MiscG.FPS() return 60 end
function MiscG.isFullscreen() return true end
function MiscS.cameraX(_, v) cam.x = v end
function MiscS.cameraY(_, v) cam.y = v end

local ShaderM = {}
function ShaderM.Set(_, folder, name)
  if tostring(name):lower() == "scaleandrotate" or tostring(folder):lower() == "kyshaders" then
    sh.active = true
    sh.name = name
    sh.floats.HorMult = sh.floats.HorMult or 1
    sh.floats.VerMult = sh.floats.VerMult or 1
  else
    error("Shader tidak didukung: " .. tostring(folder) .. "/" .. tostring(name))
  end
end
function ShaderM.Revert()
  sh.active = false
  sh.floats = {}
end
function ShaderM.SetFloat(_, k, v) sh.floats[k] = v end
function ShaderM.GetFloat(_, k) return sh.floats[k] or 0 end
function ShaderM.SetVector(_, k, ...) sh.floats[k] = { ... } end
function ShaderM.SetColor() end
function ShaderM.SetTexture() end
function ShaderM.SetInt(_, k, v) sh.floats[k] = v end
function ShaderM.GetInt(_, k) return sh.floats[k] or 0 end
function ShaderM.Test() end
function ShaderM.isActive() return sh.active end
local ShaderProxy = setmetatable({}, U.makeClass(ShaderM, { isactive = function() return sh.active end }, {}))
MiscG.ScreenShader = function() return ShaderProxy end

W.Misc = setmetatable({}, U.makeClass(MiscM, MiscG, MiscS))

function W.cameraOffset()
  local ox, oy = -cam.x, -cam.y
  if shake.left > 0 then
    local f = shake.decrease and (shake.left / shake.total) or 1
    local i = shake.intensity * f
    ox = ox + (math.random() * 2 - 1) * i
    oy = oy + (math.random() * 2 - 1) * i
  end
  return ox, oy
end

function W.screenTransform()
  -- mengembalikan hor, ver zoom (1 jika shader tidak aktif / dimatikan di pengaturan)
  if not sh.active then return 1, 1 end
  if W.settings and W.settings.get("reduceZoom") then return 1, 1 end
  return sh.floats.HorMult or 1, sh.floats.VerMult or 1
end

------------------------------------------------------------------ siklus
function W.update(dt)
  W.dt = dt
  W.time = W.time + dt
  W.waveTime = W.waveTime + dt
  W.frame = W.frame + 1
  if shake.left > 0 then shake.left = shake.left - 1 end
  updateArena()
  updatePlayer()
end

function W.afterScripts()
  compactBullets()
  checkCollisions()
end

function W.reset()
  arenaReset()
  W.bullets = {}
  cam.x, cam.y = 0, 0
  shake.left = 0
  sh.active = false; sh.floats = {}
  W.time, W.waveTime, W.frame = 0, 0, 0
  W.ppGlobal = false
  initPlayer()
end

S.hooks.arena = drawArena
S.hooks.player = drawPlayer

return W
