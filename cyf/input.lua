-- Input bergaya CYF: nilai 0 = tidak, 1 = baru ditekan, 2 = ditahan, -1 = baru dilepas
local I = {}
local raw = {}            -- sumber input frame ini (bool)
local state = {}
local polled = {}
local frame = 0
local sources = {}        -- fungsi yang mengisi raw

local KEYMAP = {
  up = "Up", down = "Down", left = "Left", right = "Right",
  z = "Confirm", ["return"] = "Confirm", kpenter = "Confirm",
  x = "Cancel", lshift = "Cancel", rshift = "Cancel",
  c = "Menu", lctrl = "Menu", rctrl = "Menu",
}
I.keyDown = {}   -- diisi love.keypressed/keyreleased

function I.addSource(fn) sources[#sources + 1] = fn end

local function readKeyboard(r)
  for k, name in pairs(KEYMAP) do
    if I.keyDown[k] then r[name] = true end
  end
  for k, v in pairs(I.keyDown) do
    if v and #k == 1 then r["key_" .. k:upper()] = true end
  end
end

function I.update()
  frame = frame + 1
  raw = {}
  readKeyboard(raw)
  for _, fn in ipairs(sources) do fn(raw) end
  -- huruf Z/X/C juga tercatat sebagai tombol huruf
  if raw.Confirm then raw.key_Z = true end
  if raw.Cancel then raw.key_X = true end
  if raw.Menu then raw.key_C = true end
  local names = {}
  for k in pairs(raw) do names[k] = true end
  for k in pairs(state) do names[k] = true end
  for k in pairs(names) do
    local prev = state[k] or 0
    local down = raw[k] and true or false
    local s
    if down then s = (prev == 1 or prev == 2) and 2 or 1
    else s = (prev == 1 or prev == 2) and -1 or 0 end
    state[k] = s
  end
end

function I.get(name) return state[name] or 0 end
function I.pressed(name) return (state[name] or 0) > 0 end
function I.getKey(letter)
  letter = tostring(letter):upper()
  polled[letter] = frame
  return state["key_" .. letter] or 0
end
-- huruf yang baru-baru ini di-poll oleh game (untuk tombol ekstra di layar)
function I.recentKeys()
  local r = {}
  for k, f in pairs(polled) do
    if frame - f < 20 and k ~= "Z" and k ~= "X" and k ~= "C" then r[#r + 1] = k end
  end
  table.sort(r)
  return r
end
function I.cYPolled() return polled.C and frame - polled.C < 20 end
function I.reset()
  raw, state, polled = {}, {}, {}
end

return I
