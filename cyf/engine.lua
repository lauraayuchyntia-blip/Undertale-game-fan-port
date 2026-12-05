-- Engine: menjalankan encounter & wave Lua milik mod dengan API CYF tiruan.
local U = require("cyf.util")
local A = require("cyf.assets")
local C = require("cyf.compat")
local S = require("cyf.scene")
local Text = require("cyf.text")
local W = require("cyf.world")
local Audio = require("cyf.audio")
local Input = require("cyf.input")
local Settings = require("cyf.settings")
local Progress = require("cyf.progress")

local E = {}
E.state = "NONE"
E.waves = {}
E.encEnv = nil
E.errors = {}
E.lastError = nil
E.running = false
E.onFinish = nil
local globalVars = {}
local almighty = {}
local almightyLoaded = false

------------------------------------------------------------------ util script
local function reportError(where, err)
  err = tostring(err)
  local first, rest = err:match("^(.-)\n(.*)$")
  local msg = where .. ": " .. (first or err)
  E.lastError = msg
  if not E.errors[msg] then
    E.errors[msg] = true
    U.log("ERROR " .. msg .. (rest and ("\n" .. rest) or ""))
  end
end

local function safeCall(where, f, ...)
  local ok, a, b, c = xpcall(f, function(e) return tostring(e) .. "\n" .. debug.traceback("", 2) end, ...)
  if not ok then reportError(where, a) return nil end
  return a, b, c
end

local function loadAlmighty()
  if almightyLoaded then return end
  almightyLoaded = true
  if love.filesystem.getInfo("almighty.lua") then
    local t = U.deserialize(love.filesystem.read("almighty.lua"))
    if type(t) == "table" then almighty = t end
  end
end

------------------------------------------------------------------ API dasar (dibagi semua script)
local function newBase()
  local base = {}
  for _, k in ipairs({ "assert", "error", "ipairs", "pairs", "next", "pcall", "xpcall", "select", "tonumber",
    "tostring", "type", "unpack", "rawget", "rawset", "rawequal", "setmetatable", "getmetatable", "collectgarbage" }) do
    base[k] = _G[k]
  end
  base.unpack = C.unpack
  base.math, base.string, base.table = math, string, table
  base.os = { time = os.time, clock = os.clock, date = os.date, difftime = os.difftime }
  base.print = function(...) U.log(...) end
  base.DEBUG = function(s) U.log("DEBUG:", s) end
  base.isCYF, base.CYFversion, base.windows, base.CYF = true, "0.6.6", false, true

  base.Player = W.Player
  base.Arena = W.Arena
  base.Misc = W.Misc

  -- Time
  local TM, TG = {}, {}
  function TG.time() return W.time end
  function TG.dt() return W.dt end
  function TG.wave() return W.waveTime end
  function TG.mult() return 1 end
  function TG.fps() return 60 end
  base.Time = setmetatable({}, U.makeClass(TM, TG, {}))

  -- Input
  local IM, IG = {}, {}
  function IM.GetKey(_, k) return Input.getKey(k) end
  for _, n in ipairs({ "Up", "Down", "Left", "Right", "Confirm", "Cancel", "Menu" }) do
    IG[n] = function() return Input.get(n) end
    IG[n:lower()] = IG[n]
  end
  base.Input = setmetatable({}, U.makeClass(IM, IG, {}))

  -- Audio
  local AM = {}
  function AM.PlaySound(_, name, vol) Audio.playSound(name, vol) end
  function AM.StopAll() Audio.stopAllSfx() end
  function AM.Stop() Audio.stopAllSfx() end
  function AM.Volume() end
  function AM.LoadFile() end
  function AM.Play() end
  function AM.Pause() end
  function AM.Unpause() end
  base.Audio = setmetatable({}, U.makeClass(AM, {}, {}))
  base.NewAudio = setmetatable({}, U.makeClass(Audio.NewAudioMethods, {}, {}))

  -- UI (UI asli CYF tidak dipakai mod ini; dibuat no-op)
  base.UI = setmetatable({}, U.makeClass({ Hide = function() end, Show = function() end }, {}, {}))
  base.Screen = {}

  -- fungsi global CYF
  base.CreateSprite = function(name, layer)
    local s = S.newSprite(name, layer)
    s._lx, s._ly = 320, 240          -- CYF membuat sprite di tengah layar
    return s
  end
  base.CreateProjectile = function(name, x, y, layer) return W.createProjectile(name, x, y, layer) end
  base.CreateProjectileAbs = function(name, x, y, layer) return W.createProjectileAbs(name, x, y, layer) end
  base.CreateLayer = function(name, rel, before) S.createLayer(name, rel, before) end
  base.SetPPCollision = function(v) W.ppGlobal = (v ~= false) end
  base.SetFrameBasedMovement = function() end
  base.BattleDialog = function() end
  base.BattleDialogue = base.BattleDialog
  base.GetCurrentState = function() return E.state end
  base.SetGlobal = function(k, v) globalVars[k] = v end
  base.GetGlobal = function(k) return globalVars[k] end
  base.SetAlMightyGlobal = function(k, v)
    loadAlmighty(); almighty[k] = v
    pcall(love.filesystem.write, "almighty.lua", U.serialize(almighty))
  end
  base.GetAlMightyGlobal = function(k) loadAlmighty() return almighty[k] end
  base.State = function(s) E.setState(s) end
  base.EndWave = function() E.endWave() end
  return base
end

------------------------------------------------------------------ environment script
local function makeEnv(base, name, isEncounter)
  local env = setmetatable({}, { __index = base })
  env._G = env
  env._scriptName = name
  local loaded = {}

  env.require = function(mod)
    if loaded[mod] ~= nil then return loaded[mod] end
    local path = A.findLua(mod) or A.findLua("Libraries/" .. mod)
    if not path then error("require: modul tidak ditemukan: " .. tostring(mod), 2) end
    local src = C.cleanSource(love.filesystem.read(path))
    local f, err = C.loadString(src, "=" .. path, env)
    if not f then error(err, 2) end
    loaded[mod] = true
    local ret = f()
    if ret ~= nil then loaded[mod] = ret end
    return loaded[mod]
  end

  env.CreateText = function(text, pos, width, layer, bubbleH)
    return Text.create(text, pos, width, layer, bubbleH, env)
  end
  env.load = function(src, chunk)
    local f, err = C.loadString(src, chunk or "=load", env)
    return f, err
  end
  return env
end

local function runFile(env, path)
  local src = C.cleanSource(love.filesystem.read(path))
  local f, err = C.loadString(src, "=" .. path, env)
  if not f then reportError(path, err) return false end
  local ok, e = xpcall(f, function(m) return tostring(m) end)
  if not ok then reportError(path, e) return false end
  return true
end

------------------------------------------------------------------ Encounter proxy
local function makeEncounterProxy()
  local proxy = {}
  proxy.Call = function(fname, ...)
    local env = E.encEnv
    local f = env and env[fname]
    if type(f) ~= "function" then
      error("Encounter.Call: fungsi tidak ada: " .. tostring(fname), 2)
    end
    -- CYF: satu argumen berupa tabel biasa dianggap daftar argumen (di-unpack)
    local n = select("#", ...)
    if n == 1 then
      local a = ...
      if type(a) == "table" and getmetatable(a) == nil then
        return f(C.unpack(a, 1, table.maxn and table.maxn(a) or #a))
      end
    end
    return f(...)
  end
  proxy.GetVar = function(k) return E.encEnv[k] end
  proxy.SetVar = function(k, v) E.encEnv[k] = v end
  proxy.call, proxy.getvar, proxy.setvar = proxy.Call, proxy.GetVar, proxy.SetVar
  return setmetatable(proxy, {
    __index = function(_, k) return E.encEnv and E.encEnv[k] end,
    __newindex = function(_, k, v) if E.encEnv then E.encEnv[k] = v end end,
  })
end

------------------------------------------------------------------ wave
function E.startWaves()
  local env = E.encEnv
  local names = env.nextwaves
  if type(names) ~= "table" then return end
  W.waveTime = 0
  local list = {}
  for i = 1, #names do list[i] = names[i] end
  for _, name in ipairs(list) do
    local path = A.findLua("Waves/" .. tostring(name))
    if not path then
      reportError("wave", "Wave tidak ditemukan: " .. tostring(name))
    else
      local wenv = makeEnv(E.base, name, false)
      wenv.Encounter = E.encProxy
      local wave = { name = name, env = wenv, ended = false }
      E.waves[#E.waves + 1] = wave
      E.onWaveStart(name)
      runFile(wenv, path)
    end
  end
end

-- statistik progres: dipanggil tiap wave baru dimulai
function E.onWaveStart(name)
  local prev = E.currentWave
  E.currentWave = name
  if name == "Wave" then
    E.fightStart = W.time
    Progress.add("plays", 1)
  elseif name == "Gameover" then
    Progress.add("deaths", 1)
  elseif name == "Credits" then
    if prev == "Wave" then
      Progress.recordClear(W.time - (E.fightStart or W.time), E.encEnv and E.encEnv.Mode)
    end
    Progress.markCredits()
  end
end

-- mulai game langsung ke Credits (seperti menekan C di layar peringatan)
function E.startCredits()
  E.start()
  local w = E.waves[1]
  if w and w.name == "Warning" then
    w.env.bye = true
    w.env.to = "Credits"
    w.env.wavetimer = math.max(w.env.wavetimer or 0, 181)
  end
end

function E.endWave()
  for _, w in ipairs(E.waves) do w.ended = true end
  W.removeAllBullets()
  E.state = "ACTIONSELECT"
end

function E.setState(new)
  local old = E.state
  E.state = new
  local env = E.encEnv
  if env and type(env.EnteringState) == "function" then
    safeCall("EnteringState", env.EnteringState, new, old)
  end
  if new == "DEFENDING" then
    E.startWaves()
  elseif new == "DONE" then
    if E.onFinish then E.onFinish() end
  end
end

------------------------------------------------------------------ siklus
local function findEncounterPath()
  local dir = A.MOD .. "/Lua/Encounters"
  local items = love.filesystem.getDirectoryItems(dir)
  table.sort(items)
  for _, it in ipairs(items) do
    if it:lower():match("%.lua$") then return dir .. "/" .. it end
  end
end

function E.start()
  S.reset()
  Text.reset()
  W.reset()
  Audio.reset()
  Input.reset()
  E.waves = {}
  E.errors = {}
  E.lastError = nil
  E.state = "NONE"
  E.currentWave = nil
  E.fightStart = nil
  globalVars = {}
  W.hitboxScale = Settings.get("hitbox") or 1
  E.base = newBase()
  E.encProxy = makeEncounterProxy()
  local env = makeEnv(E.base, "Encounter", true)
  env.Encounter = E.encProxy
  E.encEnv = env

  W.callbacks.playSound = Audio.playSound
  W.callbacks.onHit = function(bullet)
    local handled = false
    for _, w in ipairs(E.waves) do
      if not w.ended then
        local f = w.env.OnHit
        if type(f) == "function" then
          handled = true
          safeCall("OnHit", f, bullet)
        end
      end
    end
    if not handled then W.Player.Hurt(1) end
  end
  W.callbacks.onDeath = function()
    local f = E.encEnv.BeforeDeath
    if type(f) == "function" then safeCall("BeforeDeath", f) end
    if W.player.hp <= 0 then E.restartRequested = true end
  end
  W.callbacks.quit = function() if E.onFinish then E.onFinish() end end
  W.input = Input
  Text.audio = Audio

  local path = findEncounterPath()
  if not path then reportError("engine", "Encounter tidak ditemukan di " .. A.MOD) return end
  E.running = runFile(env, path) or true
  if type(env.EncounterStarting) == "function" then
    safeCall("EncounterStarting", env.EncounterStarting)
  end
end

function E.step(dt)
  Input.update()
  W.update(dt)
  Text.update()
  S.update(dt)
  local env = E.encEnv
  if env and type(env.Update) == "function" then safeCall("Encounter.Update", env.Update) end
  local snapshot = {}
  for i, w in ipairs(E.waves) do snapshot[i] = w end
  for _, w in ipairs(snapshot) do
    if not w.ended then
      local f = w.env.Update
      if type(f) == "function" then safeCall("Wave " .. w.name, f) end
    end
  end
  -- buang wave yang sudah selesai
  for i = #E.waves, 1, -1 do if E.waves[i].ended then table.remove(E.waves, i) end end
  W.afterScripts()
  Audio.flush()
  if E.restartRequested then
    E.restartRequested = false
    E.start()
  end
end

return E
