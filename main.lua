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
local L = require("cyf.lang")
local Progress = require("cyf.progress")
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
local APP_VERSION = "1.3"
local T = L.t
local buildMenus, buildLayoutBar
local copiedUntil = 0
local eraseArmedUntil = 0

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
  if m ~= "settings" and m ~= "layout" and not m:find("^set_") then prevMode = m end
  mode = m
end

local function startGame()
  Engine.start()
  gameStarted = true
  acc = 0
  setMode("game")
end

------------------------------------------------------------------ menu
local function deviceInfo()
  local ok, maj, min, rev = pcall(love.getVersion)
  local W, H = love.graphics.getDimensions()
  local lines = {
    "App v" .. APP_VERSION,
    "LOVE " .. (ok and string.format("%d.%d.%d", maj, min, rev) or "?"),
    "OS: " .. tostring(love.system.getOS()),
    string.format("Layar: %dx%d%s", W, H, Settings.get("fullscreen") and " (fullscreen)" or ""),
    "Bahasa/Lang: " .. L.get(),
  }
  return table.concat(lines, "\n")
end

local function debugReport()
  local out = { deviceInfo(), "", "Error terakhir: " .. tostring(Engine.lastError) , "", "Log:" }
  for _, l in ipairs(U.getLog()) do out[#out + 1] = l end
  return table.concat(out, "\n")
end

buildMenus = function()
  local function back() setMode(prevMode == "game" and "pause" or prevMode) end
  local function go(name) return function() setMode(name) end end

  local langItem = { type = "choice", label = T("language"), options = { L.names.id, L.names.en },
    get = function() return L.get() == "en" and 2 or 1 end,
    set = function(i)
      Settings.set("lang", i == 2 and "en" or "id")
      Settings.save()
      buildMenus()
      buildLayoutBar()
    end }

  menus.title = UI.newMenu("STRONGER THAN YOU", {
    { type = "button", label = T("play"), action = startGame },
    { type = "button", label = T("settings"), action = function() prevMode = "title"; setMode("settings") end },
    { type = "button", label = T("layout_btn"), action = function() prevMode = "title"; setMode("layout") end },
    { type = "button", label = T("progress"), action = go("progress") },
    { type = "button", label = T("about"), action = go("about") },
    langItem,
    { type = "button", label = T("quit"), action = function() love.event.quit() end },
  })

  menus.pause = UI.newMenu(T("pause_title"), {
    { type = "button", label = T("resume"), action = go("game") },
    { type = "button", label = T("settings"), action = function() prevMode = "pause"; setMode("settings") end },
    { type = "button", label = T("layout_btn"), action = function() prevMode = "pause"; setMode("layout") end },
    { type = "button", label = T("restart"), action = function() Audio.resumeAll(); startGame() end },
    { type = "button", label = T("main_menu"), action = function() Audio.reset(); gameStarted = false; setMode("title") end },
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

  local function page(title, items)
    return UI.newMenu(title, items, { label = T("back"), action = go("settings") })
  end

  menus.set_audio = page(T("t_audio"), {
    sl(T("music_vol"), "musicVol", 0, 1, 0.05, pct),
    sl(T("sfx_vol"), "sfxVol", 0, 1, 0.05, pct),
  })

  menus.set_ctrl = page(T("t_ctrl"), {
    { type = "button", label = T("layout_edit"), arrow = true, action = go("layout") },
    sl(T("opacity"), "ctrlOpacity", 0.15, 1, 0.05, pct),
    sl(T("size_all"), "ctrlScale", 0.6, 1.6, 0.05, pct),
    { type = "choice", label = T("dir_style"), options = { T("dpad"), T("stick") },
      get = function() return Settings.get("dpadMode") == "stick" and 2 or 1 end,
      set = function(i) Settings.set("dpadMode", i == 2 and "stick" or "dpad"); Settings.save() end },
    tg(T("vibrate"), "vibrate"),
  })

  menus.set_display = page(T("t_display"), {
    tg(T("fullscreen"), "fullscreen"),
    { type = "choice", label = T("fps_cap"), options = { "60", "30" },
      get = function() return Settings.get("fpsCap") == 30 and 2 or 1 end,
      set = function(i) Settings.set("fpsCap", i == 2 and 30 or 60); Settings.save() end },
    tg(T("smooth"), "smooth"),
    tg(T("reduce_zoom"), "reduceZoom"),
    tg(T("reduce_shake"), "reduceShake"),
    tg(T("show_fps"), "showFps"),
    tg(T("show_errors"), "showErrors"),
  })

  menus.set_game = page(T("t_game"), {
    sl(T("hitbox"), "hitbox", 0.4, 1.5, 0.05, pct),
  })

  menus.settings = UI.newMenu(T("settings_title"), {
    langItem,
    { type = "button", label = T("cat_audio"), arrow = true, action = go("set_audio") },
    { type = "button", label = T("cat_ctrl"), arrow = true, action = go("set_ctrl") },
    { type = "button", label = T("cat_display"), arrow = true, action = go("set_display") },
    { type = "button", label = T("cat_game"), arrow = true, action = go("set_game") },
    { type = "button", label = T("reset_all"), action = function() local lang = Settings.get("lang"); Settings.reset(); Settings.set("lang", lang); applySettings() end },
  }, { label = T("back"), action = back })

  local function yn(v) return v and T("yes") or T("no") end
  menus.progress = UI.newMenu(T("progress_title"), {
    { type = "text", text = function()
        local d = Progress.data
        return table.concat({
          T("p_plays") .. ": " .. (d.plays or 0),
          T("p_cleared") .. ": " .. (d.cleared or 0),
          T("p_deaths") .. ": " .. (d.deaths or 0),
          T("p_best") .. ": " .. Progress.formatTime(d.bestTime),
          T("p_nohit") .. ": " .. yn(d.noHit),
          T("p_noheal") .. ": " .. yn(d.noHeal),
          T("p_credits") .. ": " .. yn(d.creditsSeen),
        }, "\n")
      end },
    { type = "button", label = T("view_credits"), action = function()
        Engine.startCredits(); gameStarted = true; acc = 0; setMode("game")
      end },
    { type = "button",
      label = function() return (love.timer.getTime() < eraseArmedUntil) and T("reset_confirm") or T("reset_progress") end,
      action = function()
        if love.timer.getTime() < eraseArmedUntil then Progress.reset(); eraseArmedUntil = 0
        else eraseArmedUntil = love.timer.getTime() + 3 end
      end },
  }, { label = T("back"), action = go("title") })

  menus.about = UI.newMenu(T("about_title"), {
    { type = "label", text = T("about_game") },
    { type = "text", text = T("about_game_text") },
    { type = "label", text = T("about_controls") },
    { type = "text", text = T("about_controls_text") },
    { type = "label", text = T("about_credits") },
    { type = "text", text = T("about_credits_text") },
    { type = "label", text = T("about_tech") },
    { type = "text", text = T("about_tech_text") },
    { type = "label", text = T("about_legal") },
    { type = "text", text = T("about_legal_text") },
    { type = "label", text = T("about_device") },
    { type = "text", text = deviceInfo },
    { type = "button", label = function() return (love.timer.getTime() < copiedUntil) and T("copied") or T("copy_debug") end,
      action = function()
        pcall(love.system.setClipboardText, debugReport())
        copiedUntil = love.timer.getTime() + 2
      end },
    { type = "button", label = T("view_log"), arrow = true, action = function()
        local lines = U.getLog()
        local items = {}
        if #lines == 0 then
          items[1] = { type = "text", text = T("log_empty") }
        else
          items[1] = { type = "text", text = table.concat(lines, "\n") }
        end
        menus.log = UI.newMenu(T("log_title"), items, { label = T("back"), action = go("about") })
        setMode("log")
      end },
  }, { label = T("back"), action = go("title") })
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
  lg.printf(T("layout_hint"), Wd * 0.1, Ht * 0.02, Wd * 0.8, "center")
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
buildLayoutBar = function()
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
        { "small", T("smaller"), Wd * 0.30 }, { "big", T("bigger"), Wd * 0.50 },
        { "reset", T("reset"), Wd * 0.72 }, { "done", T("done"), Wd * 0.88 },
      }
      lg.setFont(UI.font(Ht * 0.04))
      menus.layoutBtns = {}
      for i, b in ipairs(btns) do
        local x = b[3] - bw / 2
        if i == 4 then x = Wd * 0.99 - bw end
        lg.setColor(0.15, 0.15, 0.15, 1)
        lg.rectangle("fill", x, y0, bw * 0.85, bh)
        lg.setColor(1, 1, 1, 1)
        lg.rectangle("line", x, y0, bw * 0.85, bh)
        lg.printf(b[2], x, y0 + bh * 0.25, bw * 0.85, "center")
        menus.layoutBtns[i] = { x = x, y = y0, w = bw * 0.85, h = bh, id = b[1] }
      end
      lg.setColor(1, 1, 0, 1)
      lg.print(editSel and (T("selected") .. (editSel:gsub("^k_", ""))) or T("choose"), Wd * 0.02, y0 + bh * 0.25)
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
        if b.id == "done" then Settings.save(); Touch.editing = false; setMode(prevMode == "game" and "pause" or prevMode) return end
        if b.id == "reset" then Touch.resetLayout(); Settings.save() return end
        if id then
          local cur = (lay and lay[id]) or Touch.DEFAULT[id] or { x = 0.9, y = 0.2, s = 0.7 }
          local ns = cur.s * (b.id == "big" and 1.12 or 0.89)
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
  if mode == "title" or mode == "settings" or mode == "about" or mode == "log" or mode == "progress" or mode:find("^set_") then return menus[mode] end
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
    elseif mode:find("^set_") then setMode("settings")
    elseif mode == "settings" or mode == "layout" then
      Settings.save(); setMode(prevMode == "game" and "pause" or prevMode)
    elseif mode == "log" then setMode("about")
    elseif mode == "about" or mode == "progress" then setMode("title") end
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
