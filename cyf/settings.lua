-- Pengaturan tersimpan (love.filesystem -> settings.lua)
local U = require("cyf.util")
local S = {}

local defaults = {
  musicVol = 1.0, sfxVol = 1.0,
  fpsCap = 60,            -- 60 atau 30 (frame gambar; logika tetap 60Hz)
  smooth = true,          -- penskalaan halus
  reduceZoom = false,     -- matikan efek zoom/rotasi layar
  reduceShake = false,    -- kurangi getar layar
  hitbox = 1.0,           -- skala hitbox soul (0.5 - 1.5)
  vibrate = true,
  ctrlOpacity = 0.55,
  ctrlScale = 1.0,
  dpadMode = "dpad",      -- "dpad" atau "stick"
  showFps = false,
  showErrors = true,
  lang = "id",           -- bahasa menu/UI: "id" atau "en" (teks di dalam game tidak berubah)
  fullscreen = false,     -- default: tidak fullscreen (bilah sistem Android tetap terlihat)
  layout = nil,           -- posisi kontrol kustom
}
local data = {}

function S.load()
  data = U.deepcopy(defaults)
  local info = love.filesystem.getInfo("settings.lua")
  if info then
    local t = U.deserialize(love.filesystem.read("settings.lua"))
    if type(t) == "table" then
      for k, v in pairs(t) do data[k] = v end
    end
  end
end
function S.save()
  love.filesystem.write("settings.lua", U.serialize(data))
end
function S.get(k) return data[k] end
function S.set(k, v) data[k] = v end
function S.defaults() return defaults end
function S.reset()
  data = U.deepcopy(defaults)
  S.save()
end
S.load()
return S
