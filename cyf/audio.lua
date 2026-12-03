-- Audio: Audio.PlaySound, NewAudio (channel musik), suara huruf
local U = require("cyf.util")
local A = require("cyf.assets")

local M = {}
M.musicVol = 1
M.sfxVol = 1
local pending = {}
local active = {}          -- clone source yang sedang jalan
local channels = {}
local MAX_ACTIVE = 20

local function cleanup()
  for i = #active, 1, -1 do
    if not active[i].src:isPlaying() then table.remove(active, i) end
  end
end

function M.playSound(name, vol)
  pending[#pending + 1] = { name = name, vol = vol or 1 }
end

function M.playVoice(name)
  M.playSound("Voices/" .. name, 0.8)
end

function M.stopAllSfx()
  pending = {}
  for _, a in ipairs(active) do a.src:stop() end
  active = {}
end

-- dipanggil di akhir frame
function M.flush()
  if #pending == 0 then return end
  cleanup()
  for _, p in ipairs(pending) do
    local base = A.sound(p.name)
    if base and #active < MAX_ACTIVE then
      local src = base:clone()
      src:setVolume(math.min(1, (p.vol or 1) * M.sfxVol))
      src:play()
      active[#active + 1] = { src = src }
    end
  end
  pending = {}
end

------------------------------------------------------------ NewAudio (musik)
local function chan(name)
  local c = channels[name]
  if not c then
    c = { name = name, src = nil, vol = 1, paused = false }
    channels[name] = c
  end
  return c
end

local function applyVol(c)
  if c.src then c.src:setVolume(math.min(1, c.vol * M.musicVol)) end
end

local NA = {}
function NA.CreateChannel(_, name) chan(name) end
function NA.DestroyChannel(_, name)
  local c = channels[name]
  if c and c.src then c.src:stop() end
  channels[name] = nil
end
function NA.PlayMusic(_, name, file, loop, offset)
  local c = chan(name)
  if c.src then c.src:stop() end
  local path = A.musicPath(file)
  if not path then U.warnOnce("nomusic:" .. tostring(file), "Musik tidak ada:", file) c.src = nil return end
  local ok, src = pcall(love.audio.newSource, path, "stream")
  if not ok then U.log("Gagal memuat musik:", file, src) return end
  src:setLooping(loop and true or false)
  c.src = src
  applyVol(c)
  src:play()
  if offset and offset > 0 then pcall(src.seek, src, offset, "seconds") end
  c.paused = false
end
function NA.Stop(_, name) local c = channels[name] if c and c.src then c.src:stop() end end
function NA.Pause(_, name) local c = channels[name] if c and c.src then c.src:pause(); c.paused = true end end
function NA.Unpause(_, name) local c = channels[name] if c and c.src then c.src:play(); c.paused = false end end
function NA.SetPause(_, name, v)
  local c = channels[name]
  if not c or not c.src then return end
  if v then c.src:pause(); c.paused = true else c.src:play(); c.paused = false end
end
function NA.isStopped(_, name)
  local c = channels[name]
  if not c or not c.src then return true end
  return (not c.src:isPlaying()) and not c.paused
end
function NA.isPlaying(_, name) return not NA.isStopped(_, name) end
function NA.SetPlayTime(_, name, t)
  local c = channels[name]
  if c and c.src then pcall(c.src.seek, c.src, t or 0, "seconds") end
end
function NA.GetPlayTime(_, name)
  local c = channels[name]
  if c and c.src then return c.src:tell("seconds") end
  return 0
end
function NA.SetVolume(_, name, v) local c = chan(name) c.vol = v or 1; applyVol(c) end
function NA.GetVolume(_, name) return chan(name).vol end
function NA.SetSound() end
function NA.PlaySound(_, _, name, _, vol) M.playSound(name, vol) end
function NA.StopAll() for _, c in pairs(channels) do if c.src then c.src:stop() end end end

M.NewAudioMethods = NA

function M.refreshVolumes()
  for _, c in pairs(channels) do applyVol(c) end
end

function M.pauseAll()
  for _, c in pairs(channels) do if c.src and c.src:isPlaying() then c.src:pause(); c.autoPaused = true end end
  for _, a in ipairs(active) do if a.src:isPlaying() then a.src:pause(); a.autoPaused = true end end
end
function M.resumeAll()
  for _, c in pairs(channels) do if c.autoPaused then c.src:play(); c.autoPaused = false end end
  for _, a in ipairs(active) do if a.autoPaused then a.src:play(); a.autoPaused = false end end
end

function M.reset()
  M.stopAllSfx()
  for _, c in pairs(channels) do if c.src then c.src:stop() end end
  channels = {}
end

return M
