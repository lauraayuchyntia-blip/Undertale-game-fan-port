-- Stronger Than You (CYF) untuk Android — entry point LÖVE
local U = require("cyf.util")
local Settings = require("cyf.settings")
local A = require("cyf.assets")
local S = require("cyf.scene")
local W = require("cyf.world")
local Audio = require("cyf.audio")
local Input = require("cyf.input")
local Touch = require("cyf.touch")
local UI = require("cyf.ui")
local Engine = require("cyf.engine")

local mode = "title"          -- title | game | pause | settings | layout | about
local prevMode = "title"      -- layar asal sebelum pengaturan
local canvas
local acc = 0
local drawCount = 0
local menus = {}
local fpsSmooth = 60
local editSel = nil           -- kontrol yang sedang diedit
local gameStarted = false

local STEP = 1 / 60

------------------------------------------------------------------ util layar
local function gameRect()
  local Wd, Ht = love.graphics.getDimensions()
  local sc = math.min(Wd / S.W, Ht / S.H)
  local w, h = S.W * sc, S.H * sc
  return (Wd - w) / 2, (Ht - h) / 2, w, h, sc
end

local function applySettings()
  Audio.musicVol = Settings.get("musicVol")
  Audio.sfxVol = Settings.get("sfxVol")
  Audio.refreshVolumes()
  W.hitboxScale = Settings.get("hitbox") or 1
  W.settings = Settings
  local fs = Settings.get("fullscreen") and true or false
  if love.window.getFullscreen() ~= fs then pcall(love.window.setFullscreen, fs, "desktop") end
  if canvas then canvas:setFilter(Settings.get("smooth") and "linear" or "nearest", Settings.get("smooth") and "linear" or "nearest") end
end

local function setMode(m)
  if m == "pause" then Audio.pauseAll() end
  if mode == "pause" and m == "game" then Audio.resumeAll() end
  if m ~= "settings" and m ~= "layout" then prevMode = m end
  mode = m
end

local function startGame()
  Engine.start()
  gameStarted = true
  acc = 0
  setMode("game")
end

------------------------------------------------------------------ menu
local function buildMenus()
  local function back() setMode(prevMode == "game" and "pause" or prevMode) end

  menus.title = UI.newMenu("STRONGER THAN YOU", {
    { type = "button", label = "Mulai Game", action = startGame },
    { type = "button", label = "Pengaturan", action = function() prevMode = "title"; setMode("settings") end },
    { type = "button", label = "Atur Posisi Tombol", action = function() prevMode = "title"; setMode("layout") end },
    { type = "button", label = "Tentang", action = function() setMode("about") end },
    { type = "button", label = "Keluar", action = function() love.event.quit() end },
  })

  menus.pause = UI.newMenu("PAUSE", {
    { type = "button", label = "Lanjutkan", action = function() setMode("game") end },
    { type = "button", label = "Pengaturan", action = function() prevMode = "pause"; setMode("settings") end },
    { type = "button", label = "Atur Posisi Tombol", action = function() prevMode = "pause"; setMode("layout") end },
    { type = "button", label = "Mulai Ulang", action = function() Audio.resumeAll(); startGame() end },
    { type = "button", label = "Menu Utama", action = function() Audio.reset(); gameStarted = false; setMode("title") end },
  })

  local function sl(label, key, min, max, step, fmt)
    return { type = "slider", label = label, min = min, max = max, step = step, fmt = fmt,
      get = function() return Settings.get(key) end,
      set = function(v) Settings.set(key, v); applySettings() end,
      onRelease = function() Settings.save() end }
  end
  local function tg(label, key)
    return { type = "toggle", label = label,
      get = function() return Settings.get(key) end,
      set = function(v) Settings.set(key, v); applySettings(); Settings.save() end }
  end
  local pct = function(v) return string.format("%d%%", math.floor(v * 100 + 0.5)) end

  menus.settings = UI.newMenu("PENGATURAN", {
    { type = "label", text = "-- Audio --" },
    sl("Volume Musik", "musicVol", 0, 1, 0.05, pct),
    sl("Volume Efek Suara", "sfxVol", 0, 1, 0.05, pct),
    { type = "label", text = "-- Kontroler --" },
    sl("Transparansi Tombol", "ctrlOpacity", 0.15, 1, 0.05, pct),
    sl("Ukuran Tombol", "ctrlScale", 0.6, 1.6, 0.05, pct),
    { type = "choice", label = "Gaya Arah", options = { "D-Pad", "Stick" },
      get = function() return Settings.get("dpadMode") == "stick" and 2 or 1 end,
      set = function(i) Settings.set("dpadMode", i == 2 and "stick" or "dpad"); Settings.save() end },
    tg("Getar tombol", "vibrate"),
    { type = "button", label = "Atur Posisi Tombol", action = function() setMode("layout") end },
    { type = "label", text = "-- Tampilan & Performa --" },
    { type = "choice", label = "Batas FPS Gambar", options = { "60", "30" },
      get = function() return Settings.get("fpsCap") == 30 and 2 or 1 end,
      set = function(i) Settings.set("fpsCap", i == 2 and 30 or 60); Settings.save() end },
    tg("Layar Penuh (Fullscreen)", "fullscreen"),
    tg("Penskalaan halus", "smooth"),
    tg("Kurangi zoom layar", "reduceZoom"),
    tg("Kurangi getar layar", "reduceShake"),
    tg("Tampilkan FPS", "showFps"),
    tg("Tampilkan error", "showErrors"),
    { type = "label", text = "-- Gameplay --" },
    sl("Ukuran Hitbox Soul", "hitbox", 0.4, 1.5, 0.05, pct),
    { type = "button", label = "Kembalikan Default", action = function() Settings.reset(); applySettings() end },
    { type = "button", label = "Kembali", action = back },
  })

  menus.about = UI.newMenu("TENTANG", {
    { type = "label", text = "Port Android dari mod CYF" },
    { type = "label", text = "'Stronger Than You' (Sans Fight)." },
    { type = "label", text = "Engine: LOVE2D + lapisan kompatibilitas CYF." },
    { type = "label", text = "Font menu: Pixel Operator (SIL OFL)." },
    { type = "button", label = "Kembali", action = function() setMode("title") end },
  })
end

------------------------------------------------------------------ LÖVE callbacks
function love.load()
  love.graphics.setDefaultFilter("nearest", "nearest")
  love.filesystem.remove("log.txt")
  U.logEnabled = true
  A.init()
  canvas = love.graphics.newCanvas(S.W, S.H)
  Touch.fontFn = UI.font
  buildMenus()
  applySettings()
  love.keyboard.setKeyRepeat(false)
  love.mouse.setVisible(love.system.getOS() ~= "Android")
end

local function stepGame(dt)
  acc = acc + math.min(dt, 0.1)
  local n = 0
  while acc >= STEP and n < 3 do
    Engine.step(STEP)
    acc = acc - STEP
    n = n + 1
  end
  if n == 3 then acc = 0 end
  if Touch.pauseRequested then
    Touch.pauseRequested = false
    setMode("pause")
  end
end

function love.update(dt)
  fpsSmooth = fpsSmooth * 0.95 + (1 / math.max(dt, 0.001)) * 0.05
  if mode == "game" then stepGame(dt) end
end

local function renderWorld()
  love.graphics.setCanvas({ canvas, stencil = true })
  love.graphics.clear(0, 0, 0, 1)
  love.graphics.push()
  local ox, oy = W.cameraOffset()
  if Settings.get("reduceShake") then ox, oy = ox * 0.3, oy * 0.3 end
  love.graphics.translate(ox, -oy)
  S.draw()
  love.graphics.pop()
  love.graphics.setCanvas()
end

local function drawWorld()
  local gx, gy, gw, gh, sc = gameRect()
  drawCount = drawCount + 1
  if not (Settings.get("fpsCap") == 30 and drawCount % 2 == 0 and mode == "game") then
    renderWorld()
  end
  local hz, vz = W.screenTransform()
  love.graphics.setScissor(gx, gy, gw, gh)
  love.graphics.setColor(1, 1, 1, 1)
  love.graphics.push()
  love.graphics.translate(gx + gw / 2, gy + gh / 2)
  love.graphics.scale(hz, vz)
  love.graphics.translate(-gw / 2, -gh / 2)
  love.graphics.draw(canvas, 0, 0, 0, sc, sc)
  love.graphics.pop()
  love.graphics.setScissor()
end

local function drawOverlay()
  local lg = love.graphics
  local Wd, Ht = lg.getDimensions()
  if Settings.get("showFps") then
    lg.setFont(UI.font(Ht * 0.04))
    lg.setColor(0, 1, 0, 1)
    lg.print(string.format("FPS %d", fpsSmooth + 0.5), Wd - Ht * 0.3, 4)
  end
  if Settings.get("showErrors") and Engine.lastError and (mode == "game" or mode == "pause") then
    lg.setFont(UI.font(Ht * 0.032))
    lg.setColor(1, 0.3, 0.3, 1)
    lg.printf(Engine.lastError, Wd * 0.05, Ht * 0.01, Wd * 0.9, "left")
  end
end

local function drawLayoutEditor()
  local lg = love.graphics
  local Wd, Ht = lg.getDimensions()
  local gx, gy, gw, gh = gameRect()
  lg.setColor(0.15, 0.15, 0.15, 1)
  lg.rectangle("fill", gx, gy, gw, gh)
  lg.setColor(1, 1, 1, 0.3)
  lg.rectangle("line", gx, gy, gw, gh)
  Touch.editing = true
  local forced = { "H", "N" }
  Touch.draw(true, forced)
  -- tandai kontrol terpilih
  if editSel then
    for _, c in ipairs(Touch.controls(true, forced)) do
      if c.id == editSel then
        lg.setColor(1, 1, 0, 1)
        lg.setLineWidth(4)
        lg.circle("line", c.cx, c.cy, c.r * 1.15)
      end
    end
  end
  lg.setFont(UI.font(Ht * 0.045))
  lg.setColor(1, 1, 1, 1)
  lg.printf("Seret kontrol untuk memindah. Ketuk untuk memilih, lalu atur ukuran di bawah.", Wd * 0.1, Ht * 0.02, Wd * 0.8, "center")
  menus.layoutBar:draw()
end

function love.draw()
  local lg = love.graphics
  lg.setColor(1, 1, 1, 1)
  if mode == "game" or mode == "pause" then
    lg.clear(0, 0, 0, 1)
    drawWorld()
    Touch.editing = false
    if mode == "game" then Touch.draw(true) end
    drawOverlay()
    if mode == "pause" then
      lg.setColor(0, 0, 0, 0.75)
      lg.rectangle("fill", 0, 0, lg.getWidth(), lg.getHeight())
      menus.pause:draw()
    end
  elseif mode == "layout" then
    lg.clear(0, 0, 0, 1)
    drawLayoutEditor()
  else
    lg.clear(0, 0, 0, 1)
    local m = menus[mode]
    if m then m:draw() end
  end
end

------------------------------------------------------------------ editor layout
local function buildLayoutBar()
  local bar = { items = {} }
  local function size()
    local lay = Settings.get("layout")
    local id = editSel
    if not id then return 1 end
    local l = (lay and lay[id]) or Touch.DEFAULT[id] or { s = 0.7 }
    return l.s
  end
  menus.layoutBar = {
    draw = function()
      local lg = love.graphics
      local Wd, Ht = lg.getDimensions()
      local y0 = Ht * 0.88
      local bw, bh = Wd * 0.2, Ht * 0.1
      local btns = {
        { "Kecil", Wd * 0.30 }, { "Besar", Wd * 0.50 }, { "Reset", Wd * 0.72 }, { "Selesai", Wd * 0.88 },
      }
      lg.setFont(UI.font(Ht * 0.04))
      menus.layoutBtns = {}
      for i, b in ipairs(btns) do
        local x = b[2] - bw / 2
        if i == 4 then x = Wd * 0.99 - bw end
        lg.setColor(0.15, 0.15, 0.15, 1)
        lg.rectangle("fill", x, y0, bw * 0.85, bh)
        lg.setColor(1, 1, 1, 1)
        lg.rectangle("line", x, y0, bw * 0.85, bh)
        lg.printf(b[1], x, y0 + bh * 0.25, bw * 0.85, "center")
        menus.layoutBtns[i] = { x = x, y = y0, w = bw * 0.85, h = bh, name = b[1] }
      end
      lg.setColor(1, 1, 0, 1)
      lg.print(editSel and ("Dipilih: " .. editSel:gsub("^k_", "")) or "Pilih kontrol", Wd * 0.02, y0 + bh * 0.25)
    end,
  }
end

local function layoutPointer(kind, x, y)
  local Wd, Ht = love.graphics.getDimensions()
  if kind == "down" then
    -- tombol bawah?
    for _, b in ipairs(menus.layoutBtns or {}) do
      if x >= b.x and x <= b.x + b.w and y >= b.y and y <= b.y + b.h then
        local id = editSel
        local lay = Settings.get("layout")
        if b.name == "Selesai" then Settings.save(); Touch.editing = false; setMode(prevMode == "game" and "pause" or prevMode) return end
        if b.name == "Reset" then Touch.resetLayout(); Settings.save() return end
        if id then
          local cur = (lay and lay[id]) or Touch.DEFAULT[id] or { x = 0.9, y = 0.2, s = 0.7 }
          local ns = cur.s * (b.name == "Besar" and 1.12 or 0.89)
          Touch.setLayout(id, nil, nil, math.max(0.3, math.min(2.5, ns)))
        end
        return
      end
    end
    local best, bd
    for _, c in ipairs(Touch.controls(true, { "H", "N" })) do
      local d = math.sqrt((x - c.cx) ^ 2 + (y - c.cy) ^ 2)
      if d <= c.r * 1.3 and (not bd or d < bd) then best, bd = c, d end
    end
    if best then editSel = best.id; menus.dragging = best.id end
  elseif kind == "move" then
    if menus.dragging then
      Touch.setLayout(menus.dragging, math.max(0, math.min(1, x / Wd)), math.max(0, math.min(1, y / Ht)), nil)
    end
  else
    menus.dragging = nil
  end
end

------------------------------------------------------------------ input pointer
local function activeMenu()
  if mode == "pause" then return menus.pause end
  if mode == "title" or mode == "settings" or mode == "about" then return menus[mode] end
end

local function pointer(kind, x, y)
  if mode == "layout" then return layoutPointer(kind, x, y) end
  local m = activeMenu()
  if not m then return end
  if kind == "down" then m:pointerDown(x, y)
  elseif kind == "move" then m:pointerMove(x, y)
  else m:pointerUp(x, y) end
end

function love.mousepressed(x, y, b, istouch) if b == 1 then pointer("down", x, y) end end
function love.mousemoved(x, y) pointer("move", x, y) end
function love.mousereleased(x, y, b) if b == 1 then pointer("up", x, y) end end

function love.keypressed(key)
  Input.keyDown[key] = true
  if key == "escape" or key == "androidback" or key == "ac back" then
    if mode == "game" then setMode("pause")
    elseif mode == "pause" then setMode("game")
    elseif mode == "settings" or mode == "layout" then
      Settings.save(); setMode(prevMode == "game" and "pause" or prevMode)
    elseif mode == "about" then setMode("title") end
  end
end
function love.keyreleased(key) Input.keyDown[key] = nil end

function love.focus(f)
  if not f and mode == "game" then setMode("pause") end
  if f and mode ~= "game" then end
end

function love.quit() Settings.save() end

local oldLoad = love.load
function love.load(...)
  oldLoad(...)
  buildLayoutBar()
end

Engine.onFinish = function()
  Audio.reset()
  gameStarted = false
  setMode("title")
end
