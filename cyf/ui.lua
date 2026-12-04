-- Menu sederhana yang ramah sentuhan (tombol besar, toggle, slider, pilihan)
local UI = {}
local fonts = {}

function UI.font(size)
  size = math.max(10, math.floor(size))
  if not fonts[size] then
    local ok, f = pcall(love.graphics.newFont, "assets/pixel.ttf", size)
    if not ok then f = love.graphics.newFont(size) end
    f:setFilter("nearest", "nearest")
    fonts[size] = f
  end
  return fonts[size]
end

local Menu = {}
Menu.__index = Menu

function UI.newMenu(title, items)
  local m = setmetatable({ title = title, items = items, scroll = 0, sel = nil, drag = nil }, Menu)
  return m
end

local function metrics()
  local W, H = love.graphics.getDimensions()
  local rowH = math.floor(H / 10)
  return W, H, rowH
end

function Menu:layout()
  local W, H, rowH = metrics()
  local top = rowH * 1.6
  local colW = math.min(W * 0.94, rowH * 17)
  local x0 = (W - colW) / 2
  local rects = {}
  local y = top - self.scroll
  for i, it in ipairs(self.items) do
    local h = (it.type == "label") and rowH * 0.7 or rowH
    rects[i] = { x = x0, y = y, w = colW, h = h - 6 }
    y = y + h
  end
  self.contentH = y - (top - self.scroll)
  self.viewTop, self.viewH = top, H - top - rowH * 0.3
  return rects, rowH
end

function Menu:draw()
  local lg = love.graphics
  local W, H = lg.getDimensions()
  local rects, rowH = self:layout()
  lg.setColor(1, 1, 1, 1)
  lg.setFont(UI.font(rowH * 0.56))
  local tw = lg.getFont():getWidth(self.title)
  lg.print(self.title, (W - tw) / 2, rowH * 0.45)
  lg.setScissor(0, self.viewTop - 4, W, self.viewH + 8)
  lg.setFont(UI.font(rowH * 0.40))
  local f = lg.getFont()
  for i, it in ipairs(self.items) do
    local r = rects[i]
    if r.y + r.h > self.viewTop - 10 and r.y < self.viewTop + self.viewH + 10 then
      if it.type == "label" then
        lg.setColor(0.7, 0.7, 0.7, 1)
        lg.printf(it.text, r.x, r.y, r.w, "center")
      else
        local active = (self.pressed == i)
        lg.setColor(active and 0.25 or 0.1, active and 0.25 or 0.1, active and 0.05 or 0.1, 1)
        lg.rectangle("fill", r.x, r.y, r.w, r.h)
        lg.setColor(1, active and 1 or 1, active and 0 or 1, 1)
        lg.setLineWidth(3)
        lg.rectangle("line", r.x, r.y, r.w, r.h)
        local ty = r.y + (r.h - f:getHeight()) / 2
        if it.type == "button" then
          lg.printf(it.label, r.x, ty, r.w, "center")
        elseif it.type == "toggle" then
          lg.print(it.label, r.x + 16, ty)
          local v = it.get() and "ON" or "OFF"
          lg.setColor(it.get() and 0.4 or 0.6, it.get() and 1 or 0.6, it.get() and 0.4 or 0.6, 1)
          lg.print(v, r.x + r.w - 16 - f:getWidth(v), ty)
        elseif it.type == "choice" then
          lg.print(it.label, r.x + 16, ty)
          local v = tostring(it.options[it.get()] or it.get())
          lg.setColor(1, 1, 0.3, 1)
          lg.print(v, r.x + r.w - 16 - f:getWidth(v), ty)
        elseif it.type == "slider" then
          lg.print(it.label, r.x + 16, r.y + 6)
          local val = it.get()
          local txt = it.fmt and it.fmt(val) or string.format("%.2f", val)
          lg.setColor(1, 1, 0.3, 1)
          lg.print(txt, r.x + r.w - 16 - f:getWidth(txt), r.y + 6)
          local tx0, tx1 = r.x + 16, r.x + r.w - 16
          local ty2 = r.y + r.h - 18
          lg.setColor(0.4, 0.4, 0.4, 1)
          lg.rectangle("fill", tx0, ty2 - 3, tx1 - tx0, 6)
          local t = (val - it.min) / (it.max - it.min)
          lg.setColor(1, 1, 0, 1)
          lg.rectangle("fill", tx0, ty2 - 3, (tx1 - tx0) * t, 6)
          lg.circle("fill", tx0 + (tx1 - tx0) * t, ty2, 10)
        end
      end
    end
  end
  lg.setScissor()
end

local function hit(rects, x, y)
  for i, r in ipairs(rects) do
    if x >= r.x and x <= r.x + r.w and y >= r.y and y <= r.y + r.h then return i end
  end
end

local function sliderSet(it, r, x)
  local tx0, tx1 = r.x + 16, r.x + r.w - 16
  local t = math.max(0, math.min(1, (x - tx0) / (tx1 - tx0)))
  local v = it.min + (it.max - it.min) * t
  if it.step then v = math.floor(v / it.step + 0.5) * it.step end
  v = math.max(it.min, math.min(it.max, v))
  it.set(v)
end

function Menu:pointerDown(x, y)
  local rects = self:layout()
  local i = hit(rects, x, y)
  self.down = { x = x, y = y, scroll0 = self.scroll, moved = false, i = i }
  self.pressed = i
  if i and self.items[i].type == "slider" then
    self.sliding = i
    sliderSet(self.items[i], rects[i], x)
  end
end

function Menu:pointerMove(x, y)
  if not self.down then return end
  if self.sliding then
    local rects = self:layout()
    sliderSet(self.items[self.sliding], rects[self.sliding], x)
    return
  end
  local dy = y - self.down.y
  if math.abs(dy) > 14 then self.down.moved = true; self.pressed = nil end
  if self.down.moved then
    local maxScroll = math.max(0, self.contentH - self.viewH)
    self.scroll = math.max(0, math.min(maxScroll, self.down.scroll0 - dy))
  end
end

function Menu:pointerUp(x, y)
  local d = self.down
  self.down, self.pressed = nil, nil
  if self.sliding then
    local it = self.items[self.sliding]
    self.sliding = nil
    if it.onRelease then it.onRelease() end
    return
  end
  if not d or d.moved or not d.i then return end
  local rects = self:layout()
  local i = hit(rects, x, y)
  if i ~= d.i then return end
  local it = self.items[i]
  if it.type == "button" then
    if it.action then it.action() end
  elseif it.type == "toggle" then
    it.set(not it.get())
  elseif it.type == "choice" then
    local n = #it.options
    it.set((it.get() % n) + 1)
  end
end

return UI
