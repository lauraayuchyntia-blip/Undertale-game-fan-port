local U = {}

function U.clamp(v, a, b) if v < a then return a elseif v > b then return b end return v end
function U.round(v) return math.floor(v + 0.5) end
function U.lerp(a, b, t) return a + (b - a) * t end

-- Log sederhana (disimpan ke log.txt untuk debugging di HP)
local logLines = {}
function U.log(...)
  local parts = {}
  for i = 1, select("#", ...) do parts[#parts + 1] = tostring((select(i, ...))) end
  local line = table.concat(parts, " ")
  if #logLines < 400 then logLines[#logLines + 1] = line end
  if love and love.filesystem and U.logEnabled then
    pcall(love.filesystem.append, "log.txt", line .. "\n")
  end
  if print then print("[CYF] " .. line) end
end
U.logEnabled = false
function U.getLog() return logLines end

local warned = {}
function U.warnOnce(key, ...)
  if warned[key] then return end
  warned[key] = true
  U.log(...)
end

-- Serialisasi tabel sederhana (angka, string, boolean, tabel bersarang)
local function ser(v, indent)
  local t = type(v)
  if t == "number" or t == "boolean" then return tostring(v) end
  if t == "string" then return string.format("%q", v) end
  if t == "table" then
    local out = {}
    local keys = {}
    for k in pairs(v) do keys[#keys + 1] = k end
    table.sort(keys, function(a, b) return tostring(a) < tostring(b) end)
    for _, k in ipairs(keys) do
      local val = v[k]
      if type(val) ~= "function" and type(val) ~= "userdata" then
        local ks
        if type(k) == "string" and k:match("^[%a_][%w_]*$") then ks = k
        else ks = "[" .. ser(k) .. "]" end
        out[#out + 1] = indent .. "  " .. ks .. " = " .. ser(val, indent .. "  ")
      end
    end
    return "{\n" .. table.concat(out, ",\n") .. "\n" .. indent .. "}"
  end
  return "nil"
end
function U.serialize(t) return "return " .. ser(t, "") end

function U.deserialize(s)
  local f
  if setfenv then
    f = loadstring(s)
    if f then setfenv(f, {}) end
  else
    f = load(s, "data", "t", {})
  end
  if not f then return nil end
  local ok, res = pcall(f)
  if ok then return res end
  return nil
end

function U.deepcopy(t)
  if type(t) ~= "table" then return t end
  local r = {}
  for k, v in pairs(t) do r[k] = U.deepcopy(v) end
  return r
end

-- Membuat objek "proxy" bergaya userdata CYF: method dipanggil dengan titik (obj.Method(...)),
-- bukan titik dua. Method di-bind secara lazy per objek.
function U.makeClass(Methods, Getters, Setters, rawNames)
  -- MoonSharp (Lua milik CYF) tidak peka huruf besar/kecil pada member userdata,
  -- dan beberapa script mod memakai ".remove()", ".isactive", dst. Buat peta lowercase.
  local lower = {}
  for k in pairs(Methods) do if type(k) == "string" then lower[k:lower()] = k end end
  for k in pairs(Getters) do if type(k) == "string" then lower[k:lower()] = k end end
  for k in pairs(Setters) do if type(k) == "string" then lower[k:lower()] = k end end
  rawNames = rawNames or { "alpha", "rotation", "xscale", "yscale", "color", "loopmode", "progressmode",
                           "ppcollision", "animcomplete", "sprite" }
  local rawLower = {}
  for _, k in ipairs(rawNames) do rawLower[k:lower()] = k end

  local mt = {}
  mt.__index = function(t, k)
    local m = Methods[k]
    if m then
      local f = function(...) return m(t, ...) end
      rawset(t, k, f)
      return f
    end
    local g = Getters[k]
    if g then return g(t) end
    if type(k) == "string" then
      local lk = k:lower()
      local canon = lower[lk]
      if canon and canon ~= k then return t[canon] end
      local rk = rawLower[lk]
      if rk and rk ~= k then return rawget(t, rk) end
      if k:match("^%u") then
        -- method CYF yang belum diimplementasikan: jangan crash, catat saja
        U.warnOnce("stub:" .. k, "API belum ada: ." .. k)
        return function() end
      end
    end
    return nil
  end
  mt.__newindex = function(t, k, v)
    local s = Setters[k]
    if s then s(t, v) return end
    if type(k) == "string" then
      local canon = lower[k:lower()]
      if canon and canon ~= k and Setters[canon] then Setters[canon](t, v) return end
      local rk = rawLower[k:lower()]
      if rk and rk ~= k then rawset(t, rk, v) return end
    end
    rawset(t, k, v)
  end
  return mt
end

return U
