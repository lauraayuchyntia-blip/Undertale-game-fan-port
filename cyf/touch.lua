-- Kontroler layar sentuh: D-pad / stick, tombol Z X C, tombol pause, tombol ekstra (H, N, ...).
-- Posisi & ukuran bisa diatur (mode edit di menu).
local Settings = require("cyf.settings")
local Input = require("cyf.input")

local T = {}
T.editing = false
T.pressedPrev = {}
T.fontFn = nil           -- fungsi (size) -> Font, diisi ui

local DEFAULT = {
  dpad  = { x = 0.14, y = 0.70, s = 1.0 },
  z     = { x = 0.91, y = 0.70, s = 1.15 },
  x     = { x = 0.80, y = 0.84, s = 1.0 },
  c     = { x = 0.80, y = 0.56, s = 0.85 },
  pause = { x = 0.03, y = 0.07, s = 0.6 },
}
T.DEFAULT = DEFAULT

local function layoutOf(id)
  local lay = Settings.get("layout")
  if lay and lay[id] then return lay[id] end
  return DEFAULT[id]
end

function T.setLayout(id, x, y, s)
  local lay = Settings.get("layout") or {}
  local cur = lay[id] or DEFAULT[id] or { x = 0.9, y = 0.2, s = 0.8 }
  lay[id] = { x = x or cur.x, y = y or cur.y, s = s or cur.s }
  Settings.set("layout", lay)
end
function T.resetLayout() Settings.set("layout", nil) end

local function dims()
  local W, H = love.graphics.getDimensions()
  return W, H
end

-- daftar kontrol aktif: {id, cx, cy, r, label}
function T.controls(includeExtras, forcedKeys)
  local W, H = dims()
  local base = math.min(W, H) * 0.115 * (Settings.get("ctrlScale") or 1)
  local list = {}
  local function add(id, label, shape)
    local l = layoutOf(id)
    local r = base * l.s * (shape == "dpad" and 1.75 or 1)
    list[#list + 1] = { id = id, label = label, cx = l.x * W, cy = l.y * H, r = r, shape = shape }
  end
  add("dpad", "", "dpad")
  add("z", "Z")
  add("x", "X")
  add("c", "C")
  add("pause", "II")
  if includeExtras then
    local keys = forcedKeys or Input.recentKeys()
    for i, k in ipairs(keys) do
      local id = "k_" .. k
      local l = layoutOf(id)
      local d = { x = 0.93, y = 0.12 + (i - 1) * 0.13, s = 0.7 }
      local ll = (Settings.get("layout") and Settings.get("layout")[id]) or d
      list[#list + 1] = { id = id, label = k, cx = ll.x * W, cy = ll.y * H, r = base * ll.s, extra = true }
    end
  end
  return list
end

local function touches()
  local pts = {}
  local ids = love.touch.getTouches()
  for _, id in ipairs(ids) do
    local x, y = love.touch.getPosition(id)
    pts[#pts + 1] = { id = id, x = x, y = y }
  end
  if #pts == 0 and love.mouse.isDown(1) and love.system.getOS() ~= "Android" and love.system.getOS() ~= "iOS" then
    local x, y = love.mouse.getPosition()
    pts[1] = { id = "mouse", x = x, y = y }
  end
  return pts
end

local owner = {}     -- id sentuhan -> "dpad"
T.stick = { x = 0, y = 0, active = false }
T.pauseRequested = false
T.hot = {}           -- kontrol yang sedang ditekan (untuk gambar)

local function poll(raw)
  if T.editing then T.hot = {} return end
  local pts = touches()
  local seen = {}
  local controls = T.controls(true)
  local dpad
  for _, c in ipairs(controls) do if c.id == "dpad" then dpad = c end end
  local hot = {}
  T.stick.active = false
  T.stick.x, T.stick.y = 0, 0
  local pauseNow = false
  for _, p in ipairs(pts) do
    seen[p.id] = true
    -- kepemilikan sentuhan
    if owner[p.id] == nil then
      local dx, dy = p.x - dpad.cx, p.y - dpad.cy
      if dx * dx + dy * dy <= (dpad.r * 1.25) ^ 2 then owner[p.id] = "dpad" else owner[p.id] = "btn" end
    end
    if owner[p.id] == "dpad" then
      local dx, dy = p.x - dpad.cx, p.y - dpad.cy
      local len = math.sqrt(dx * dx + dy * dy)
      T.stick.active = true
      local lim = dpad.r
      local nx, ny = dx, dy
      if len > lim then nx, ny = dx / len * lim, dy / len * lim end
      T.stick.x, T.stick.y = nx / lim, ny / lim
      local th = 0.32
      if T.stick.x < -th then raw.Left = true elseif T.stick.x > th then raw.Right = true end
      if T.stick.y < -th then raw.Up = true elseif T.stick.y > th then raw.Down = true end
    else
      for _, c in ipairs(controls) do
        if c.id ~= "dpad" then
          local dx, dy = p.x - c.cx, p.y - c.cy
          if dx * dx + dy * dy <= (c.r * 1.2) ^ 2 then
            hot[c.id] = true
            if c.id == "z" then raw.Confirm = true
            elseif c.id == "x" then raw.Cancel = true
            elseif c.id == "c" then raw.Menu = true
            elseif c.id == "pause" then pauseNow = true
            elseif c.extra then raw["key_" .. c.label] = true end
          end
        end
      end
    end
  end
  for id in pairs(owner) do if not seen[id] then owner[id] = nil end end
  if pauseNow and not T.pauseHeld then T.pauseRequested = true end
  T.pauseHeld = pauseNow
  -- getar singkat saat tombol baru ditekan
  if Settings.get("vibrate") then
    for id in pairs(hot) do
      if not T.hot[id] and id ~= "pause" then pcall(love.system.vibrate, 0.015) end
    end
  end
  T.hot = hot
  if raw.Left or raw.Right or raw.Up or raw.Down then T.hot.dpad = true end
end

Input.addSource(poll)

function T.draw(showExtras, forcedKeys)
  local lg = love.graphics
  local op = Settings.get("ctrlOpacity") or 0.5
  local controls = T.controls(showExtras, forcedKeys)
  local font = T.fontFn and T.fontFn(math.floor(math.min(lg.getDimensions()) * 0.06)) or lg.getFont()
  lg.setFont(font)
  for _, c in ipairs(controls) do
    local hot = T.hot[c.id]
    if c.shape == "dpad" then
      local r = c.r
      lg.setColor(1, 1, 1, op * 0.35)
      lg.circle("fill", c.cx, c.cy, r)
      lg.setColor(1, 1, 1, op * 0.9)
      lg.circle("line", c.cx, c.cy, r)
      -- panah
      local a = r * 0.62
      local function tri(x1, y1, x2, y2, x3, y3, on)
        lg.setColor(1, 1, 1, op * (on and 1.2 or 0.7))
        lg.polygon("fill", x1, y1, x2, y2, x3, y3)
      end
      local s = T.stick
      local dead = r * 0.2
      tri(c.cx, c.cy - a, c.cx - dead, c.cy - a + dead * 1.6, c.cx + dead, c.cy - a + dead * 1.6, s.active and s.y < -0.32)
      tri(c.cx, c.cy + a, c.cx - dead, c.cy + a - dead * 1.6, c.cx + dead, c.cy + a - dead * 1.6, s.active and s.y > 0.32)
      tri(c.cx - a, c.cy, c.cx - a + dead * 1.6, c.cy - dead, c.cx - a + dead * 1.6, c.cy + dead, s.active and s.x < -0.32)
      tri(c.cx + a, c.cy, c.cx + a - dead * 1.6, c.cy - dead, c.cx + a - dead * 1.6, c.cy + dead, s.active and s.x > 0.32)
      if Settings.get("dpadMode") == "stick" then
        lg.setColor(1, 1, 1, op * 1.1)
        lg.circle("fill", c.cx + s.x * r * 0.6, c.cy + s.y * r * 0.6, r * 0.28)
      end
    else
      lg.setColor(1, 1, 1, op * (hot and 0.9 or 0.35))
      lg.circle("fill", c.cx, c.cy, c.r)
      lg.setColor(1, 1, 1, op * 1.1)
      lg.circle("line", c.cx, c.cy, c.r)
      lg.setColor(0, 0, 0, math.min(1, op * 1.6))
      local f = lg.getFont()
      local tw, th = f:getWidth(c.label), f:getHeight()
      lg.setColor(1, 1, 1, math.min(1, op * 1.8))
      lg.print(c.label, c.cx - tw / 2, c.cy - th / 2)
    end
  end
end

return T
