-- Progres & statistik tersimpan (mod aslinya tidak punya sistem save, jadi ini fitur tambahan port)
local U = require("cyf.util")
local P = {}

local defaults = {
  plays = 0,            -- berapa kali pertarungan (wave utama) dimulai
  cleared = 0,          -- berapa kali sampai ending -> credits
  deaths = 0,           -- berapa kali Game Over
  bestTime = nil,       -- waktu tercepat sampai ending (detik)
  noHit = false,        -- pernah tamat dengan mode No Hit
  noHeal = false,       -- pernah tamat dengan mode No Heal
  creditsSeen = false,
}
P.data = U.deepcopy(defaults)

function P.load()
  P.data = U.deepcopy(defaults)
  if love.filesystem.getInfo("progress.lua") then
    local t = U.deserialize(love.filesystem.read("progress.lua"))
    if type(t) == "table" then for k, v in pairs(t) do P.data[k] = v end end
  end
end

function P.save()
  pcall(love.filesystem.write, "progress.lua", U.serialize(P.data))
end

function P.add(key, n)
  P.data[key] = (P.data[key] or 0) + (n or 1)
  P.save()
end

function P.recordClear(seconds, mode)
  local d = P.data
  d.cleared = (d.cleared or 0) + 1
  if seconds and seconds > 30 and (not d.bestTime or seconds < d.bestTime) then d.bestTime = seconds end
  if mode == "NoHit" then d.noHit = true end
  if mode == "NoHeal" then d.noHeal = true end
  P.save()
end

function P.markCredits()
  P.data.creditsSeen = true
  P.save()
end

function P.reset()
  P.data = U.deepcopy(defaults)
  P.save()
end

function P.formatTime(sec)
  if not sec then return "--:--" end
  sec = math.floor(sec + 0.5)
  return string.format("%d:%02d", math.floor(sec / 60), sec % 60)
end

P.load()
return P
