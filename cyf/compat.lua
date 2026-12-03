-- Kompatibilitas LuaJIT (Lua 5.1) <-> Lua 5.2+ (dipakai juga saat tes headless)
local C = {}

C.unpack = table.unpack or unpack
if not table.unpack then table.unpack = unpack end
math.atan2 = math.atan2 or function(y, x) return math.atan(y, x) end

-- Muat string kode Lua dengan environment tertentu
function C.loadString(src, chunkname, env)
  if setfenv then
    local f, err = loadstring(src, chunkname)
    if not f then return nil, err end
    setfenv(f, env)
    return f
  else
    return load(src, chunkname, "t", env)
  end
end

-- MoonSharp (Lua milik CYF) menerima operator "!=" ; Lua standar tidak. Ganti jadi "~="
-- di luar string dan komentar.
local function fixOperators(s)
  if not s:find("!=", 1, true) then return s end
  local out, n, i = {}, #s, 1
  local last = 1
  while i <= n do
    local c = s:sub(i, i)
    if c == "-" and s:sub(i, i + 1) == "--" then
      local eq = s:match("^%-%-%[(=*)%[", i)
      if eq then
        local _, e = s:find("]" .. eq .. "]", i, true)
        i = (e or n) + 1
      else
        local e = s:find("\n", i, true)
        i = (e or n) + 1
      end
    elseif c == "[" and s:match("^%[=*%[", i) then
      local eq = s:match("^%[(=*)%[", i)
      local _, e = s:find("]" .. eq .. "]", i, true)
      i = (e or n) + 1
    elseif c == '"' or c == "'" then
      local j = i + 1
      while j <= n do
        local d = s:sub(j, j)
        if d == "\\" then j = j + 2
        elseif d == c or d == "\n" then break
        else j = j + 1 end
      end
      i = j + 1
    elseif c == "!" and s:sub(i + 1, i + 1) == "=" then
      out[#out + 1] = s:sub(last, i - 1)
      out[#out + 1] = "~="
      i = i + 2
      last = i
    else
      i = i + 1
    end
  end
  out[#out + 1] = s:sub(last)
  return table.concat(out)
end

-- Hapus BOM, ubah CRLF -> LF, perbaiki sintaks khusus MoonSharp
function C.cleanSource(s)
  if s:sub(1, 3) == "\239\187\191" then s = s:sub(4) end
  s = s:gsub("\r\n", "\n"):gsub("\r", "\n")
  return fixOperators(s)
end

return C
