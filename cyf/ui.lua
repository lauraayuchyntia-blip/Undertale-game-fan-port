-- Menu ramah sentuhan: tombol besar, saklar, slider, pilihan, footer tetap (Kembali)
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

-- items: daftar baris; footer: {label=, action=} tombol tetap di bawah layar (opsional)
function UI.newMenu(title, items, footer)
  return setmetatable({ title = title, items = items, footer = footer, scroll = 0 }, Menu)
end

local function metrics()
  local W, H = love.graphics.getDimensions()
  return W, H, math.floor(H / 10)
end

function Menu:layout()
  local W, H, rowH = metrics()
  local top = rowH * 1.5
  local colW = math.min(W * 0.92, rowH * 15)
  local x0 = (W - colW) / 2
  local footerH = self.footer and rowH * 1.1 or 0
  local rects = {}
  local y = top - self.scroll
  for i, it in ipairs(self.items) do
    local h = (it.type == "label") and rowH * 0.6 or rowH
    if it.type == "text" then
      local f = UI.font(rowH * 0.32)
      local txt = type(it.text) == "function" and it.text() or it.text
      it._txt = txt
      local _, lines = f:getWrap(txt, colW - rowH * 0.5)
      h = (lines and #lines or 1) * f:getHeight() * 1.2 + rowH * 0.35
    end
    rects[i] = { x = x0, y = y, w = colW, h = h - 8 }
    y = y + h
  end
  self.contentH = y - (top - self.scroll)
  self.viewTop = top
  self.viewH = H - top - footerH - rowH * 0.15
  if self.footer then
    self.footerRect = { x = x0, y = H - rowH * 1.0, w = colW, h = rowH * 0.85 }
  end
  return rects, rowH
end

local function panel(lg, r, active)
  lg.setColor(active and 0.22 or 0.08, active and 0.22 or 0.08, active and 0.06 or 0.11, 1)
  lg.rectangle("fill", r.x, r.y, r.w, r.h, 6, 6)
  lg.setLineWidth(2)
  if active then lg.setColor(1, 1, 0.2, 1) else lg.setColor(0.38, 0.38, 0.5, 1) end
  lg.rectangle("line", r.x, r.y, r.w, r.h, 6, 6)
end

function Menu:draw()
  local lg = love.graphics
  local W, H = lg.getDimensions()
  local rects, rowH = self:layout()
  -- judul
  lg.setColor(1, 1, 1, 1)
  lg.setFont(UI.font(rowH * 0.55))
  local tw = lg.getFont():getWidth(self.title)
  lg.print(self.title, (W - tw) / 2, rowH * 0.4)
  lg.setColor(0.35, 0.35, 0.5, 1)
  lg.rectangle("fill", rects[1] and rects[1].x or W * 0.1, rowH * 1.2, rects[1] and rects[1].w or W * 0.8, 2)

  lg.setScissor(0, self.viewTop - 6, W, self.viewH + 12)
  local font = UI.font(rowH * 0.38)
  lg.setFont(font)
  local fh = font:getHeight()
  for i, it in ipairs(self.items) do
    local r = rects[i]
    if r.y + r.h > self.viewTop - 10 and r.y < self.viewTop + self.viewH + 10 then
      if it.type == "label" then
        lg.setColor(1, 0.85, 0.2, 1)
        lg.print(it.text, r.x + 4, r.y + (r.h - fh) / 2)
      elseif it.type == "text" then
        lg.setColor(0.06, 0.06, 0.09, 1)
        lg.rectangle("fill", r.x, r.y, r.w, r.h, 6, 6)
        lg.setColor(0.88, 0.88, 0.92, 1)
        lg.setFont(UI.font(rowH * 0.32))
        lg.printf(it._txt or "", r.x + rowH * 0.25, r.y + rowH * 0.15, r.w - rowH * 0.5, "left")
        lg.setFont(font)
      else
        panel(lg, r, self.pressed == i)
        local pad = rowH * 0.25
        local ty = r.y + (r.h - fh) / 2
        lg.setColor(1, 1, 1, 1)
        if it.type == "button" then
          local lbl = type(it.label) == "function" and it.label() or it.label
          lg.printf(lbl, r.x, ty, r.w, "center")
          if it.arrow then lg.print(">", r.x + r.w - pad - font:getWidth(">"), ty) end
        elseif it.type == "toggle" then
          lg.print(it.label, r.x + pad, ty)
          local on = it.get() and true or false
          local sh = rowH * 0.46
          local sw = sh * 2
          local sx, sy = r.x + r.w - pad - sw, r.y + (r.h - sh) / 2
          if on then lg.setColor(0.2, 0.7, 0.3, 1) else lg.setColor(0.28, 0.28, 0.32, 1) end
          lg.rectangle("fill", sx, sy, sw, sh, sh / 2, sh / 2)
          lg.setColor(1, 1, 1, 1)
          lg.circle("fill", on and (sx + sw - sh / 2) or (sx + sh / 2), sy + sh / 2, sh / 2 - 4)
        elseif it.type == "choice" then
          lg.print(it.label, r.x + pad, ty)
          local v = "<  " .. tostring(it.options[it.get()] or it.get()) .. "  >"
          lg.setColor(1, 1, 0.3, 1)
          lg.print(v, r.x + r.w - pad - font:getWidth(v), ty)
        elseif it.type == "slider" then
          lg.print(it.label, r.x + pad, r.y + 6)
          local val = it.get()
          local txt = it.fmt and it.fmt(val) or string.format("%.2f", val)
          lg.setColor(1, 1, 0.3, 1)
          lg.print(txt, r.x + r.w - pad - font:getWidth(txt), r.y + 6)
          local tx0, tx1 = r.x + pad, r.x + r.w - pad
          local ty2 = r.y + r.h - rowH * 0.2
          local t = math.max(0, math.min(1, (val - it.min) / (it.max - it.min)))
          lg.setColor(0.3, 0.3, 0.38, 1)
          lg.rectangle("fill", tx0, ty2 - 4, tx1 - tx0, 8, 4, 4)
          lg.setColor(1, 0.9, 0.1, 1)
          lg.rectangle("fill", tx0, ty2 - 4, (tx1 - tx0) * t, 8, 4, 4)
          lg.setColor(1, 1, 1, 1)
          lg.circle("fill", tx0 + (tx1 - tx0) * t, ty2, rowH * 0.17)
        end
      end
    end
  end
  lg.setScissor()

  -- indikator scroll
  if self.contentH > self.viewH then
    local trackH = self.viewH
    local barH = math.max(24, trackH * self.viewH / self.contentH)
    local maxScroll = self.contentH - self.viewH
    local by = self.viewTop + (trackH - barH) * (self.scroll / maxScroll)
    lg.setColor(1, 1, 1, 0.35)
    lg.rectangle("fill", W - 8, by, 4, barH, 2, 2)
  end

  -- footer tetap
  if self.footer then
    local fr = self.footerRect
    panel(lg, fr, self.pressedFooter)
    lg.setFont(font)
    lg.setColor(1, 1, 1, 1)
    lg.printf(self.footer.label, fr.x, fr.y + (fr.h - fh) / 2, fr.w, "center")
  end
end

local function inRect(r, x, y) return x >= r.x and x <= r.x + r.w and y >= r.y and y <= r.y + r.h end

local function hit(rects, x, y)
  for i, r in ipairs(rects) do if inRect(r, x, y) then return i end end
end

local function sliderSet(it, r, x)
  local pad = 20
  local tx0, tx1 = r.x + pad, r.x + r.w - pad
  local t = math.max(0, math.min(1, (x - tx0) / (tx1 - tx0)))
  local v = it.min + (it.max - it.min) * t
  if it.step then v = math.floor(v / it.step + 0.5) * it.step end
  it.set(math.max(it.min, math.min(it.max, v)))
end

function Menu:pointerDown(x, y)
  local rects = self:layout()
  if self.footer and inRect(self.footerRect, x, y) then
    self.pressedFooter = true
    self.down = { footer = true }
    return
  end
  local i = (y >= self.viewTop and y <= self.viewTop + self.viewH) and hit(rects, x, y) or nil
  if i and (self.items[i].type == "label" or self.items[i].type == "text") then i = nil end
  self.down = { x = x, y = y, scroll0 = self.scroll, moved = false, i = i }
  self.pressed = i
  if i and self.items[i].type == "slider" then
    self.sliding = i
    sliderSet(self.items[i], rects[i], x)
  end
end

function Menu:pointerMove(x, y)
  if not self.down or self.down.footer then return end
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
  self.down, self.pressed, self.pressedFooter = nil, nil, false
  if not d then return end
  if d.footer then
    if self.footer and inRect(self.footerRect, x, y) and self.footer.action then self.footer.action() end
    return
  end
  if self.sliding then
    local it = self.items[self.sliding]
    self.sliding = nil
    if it.onRelease then it.onRelease() end
    return
  end
  if d.moved or not d.i then return end
  local rects = self:layout()
  if hit(rects, x, y) ~= d.i then return end
  local it = self.items[d.i]
  if it.type == "button" then
    if it.action then it.action() end
  elseif it.type == "toggle" then
    it.set(not it.get())
  elseif it.type == "choice" then
    it.set((it.get() % #it.options) + 1)
  end
end

return UI
