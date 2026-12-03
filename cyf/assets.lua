-- Pencarian & cache aset. Pencarian tidak peka huruf besar/kecil (Windows -> Android/Linux),
-- mod dicari dulu, lalu folder Default.
local U = require("cyf.util")
local A = {}

local lfs = love.filesystem
local index = {}        -- path lowercase -> path asli
local imageCache = {}
local dataCache = {}
local soundCache = {}
local fontDefCache = {}

A.MOD = "game/Mod"
A.DEFAULT = "game/Default"
A.smooth = false

local function scan(dir)
  for _, item in ipairs(lfs.getDirectoryItems(dir)) do
    local p = dir .. "/" .. item
    local info = lfs.getInfo(p)
    if info and info.type == "directory" then scan(p)
    elseif info then index[p:lower()] = p end
  end
end

function A.init()
  index = {}
  scan("game")
end

local function norm(name)
  name = tostring(name):gsub("\\", "/"):gsub("^/+", "")
  return name
end

-- cari file; kembalikan path asli atau nil
function A.find(kind, name, exts)
  name = norm(name)
  local lname = name:lower()
  local subdirs = { sprite = "Sprites", sound = "Sounds", music = "Audio", shader = "Shaders", lua = "Lua" }
  local sub = subdirs[kind]
  for _, root in ipairs({ A.MOD, A.DEFAULT }) do
    for _, ext in ipairs(exts) do
      local key = (root .. "/" .. sub .. "/" .. lname .. ext):lower()
      if index[key] then return index[key] end
    end
  end
  return nil
end

function A.findLua(name)
  name = norm(name)
  local key = (A.MOD .. "/Lua/" .. name):lower()
  if index[key] then return index[key] end
  if index[key .. ".lua"] then return index[key .. ".lua"] end
  return nil
end

-- tekstur
local blank
local function blankImage()
  if not blank then
    local d = love.image.newImageData(1, 1)
    d:setPixel(0, 0, 0, 0, 0, 0)
    blank = love.graphics.newImage(d)
  end
  return blank
end

function A.image(name)
  local key = norm(name):lower()
  local c = imageCache[key]
  if c then return c.img, c.w, c.h, c.path end
  local path = A.find("sprite", name, { ".png", "" })
  if not path then
    U.warnOnce("missing:" .. key, "Sprite tidak ditemukan:", name)
    local img = blankImage()
    imageCache[key] = { img = img, w = 1, h = 1 }
    return img, 1, 1
  end
  local ok, img = pcall(love.graphics.newImage, path)
  if not ok then
    U.warnOnce("badimg:" .. key, "Gagal memuat sprite:", name, img)
    img = blankImage()
    imageCache[key] = { img = img, w = 1, h = 1 }
    return img, 1, 1
  end
  img:setFilter("nearest", "nearest")
  local w, h = img:getDimensions()
  imageCache[key] = { img = img, w = w, h = h, path = path }
  return img, w, h, path
end

-- ImageData (untuk tabrakan per-piksel), dimuat malas
function A.imageData(name)
  local key = norm(name):lower()
  if dataCache[key] ~= nil then return dataCache[key] or nil end
  local _, _, _, path = A.image(name)
  if not path then dataCache[key] = false return nil end
  local ok, d = pcall(love.image.newImageData, path)
  if not ok then dataCache[key] = false return nil end
  dataCache[key] = d
  return d
end

-- suara efek (static)
function A.sound(name)
  local key = norm(name):lower()
  local c = soundCache[key]
  if c ~= nil then return c or nil end
  local path = A.find("sound", name, { ".wav", ".ogg", ".mp3", "" })
  if not path then
    U.warnOnce("missing_snd:" .. key, "Suara tidak ditemukan:", name)
    soundCache[key] = false
    return nil
  end
  local ok, src = pcall(love.audio.newSource, path, "static")
  if not ok then
    U.warnOnce("bad_snd:" .. key, "Gagal memuat suara:", name, src)
    soundCache[key] = false
    return nil
  end
  soundCache[key] = src
  return src
end

-- musik (stream baru tiap panggilan)
function A.musicPath(name)
  return A.find("music", name, { ".ogg", ".wav", ".mp3", "" })
end

-- ========== Font bitmap CYF (atlas PNG + XML) ==========
local NAMED = {
  ampersand = "&", asterisk = "*", backslash = "\\", colon = ":", dot = ".",
  doublequote = '"', lt = "<", rt = ">", pipe = "|", questionmark = "?",
  slash = "/", space = " ",
}

local function findFont(name)
  local lname = name:lower()
  for _, root in ipairs({ A.MOD, A.DEFAULT }) do
    local base = (root .. "/Sprites/UI/Fonts/" .. lname):lower()
    if index[base .. ".xml"] and index[base .. ".png"] then
      return index[base .. ".xml"], index[base .. ".png"]
    end
  end
end

function A.fontDef(name)
  local key = tostring(name):lower()
  local c = fontDefCache[key]
  if c ~= nil then return c or nil end
  local xmlPath, pngPath = findFont(key)
  if not xmlPath then
    fontDefCache[key] = false
    U.warnOnce("nofont:" .. key, "Font tidak ditemukan:", name)
    return nil
  end
  local xml = lfs.read(xmlPath)
  local img = love.graphics.newImage(pngPath)
  img:setFilter("nearest", "nearest")
  local W, H = img:getDimensions()
  local def = {
    name = key, img = img, chars = {},
    linespacing = tonumber(xml:match("<linespacing>%s*([%d%.%-]+)")) or 20,
    voice = xml:match("<voice>%s*(.-)%s*</voice>"),
    color = xml:match("<color>%s*(%x+)%s*</color>"),
  }
  for cname, x, y, w, h in xml:gmatch('<sprite name="(.-)">%s*<rect x="(%-?%d+)" y="(%-?%d+)" w="(%d+)" h="(%d+)"') do
    cname = cname:gsub("&quot;", '"'):gsub("&amp;", "&"):gsub("&lt;", "<"):gsub("&gt;", ">")
    local ch = NAMED[cname] or cname
    x, y, w, h = tonumber(x), tonumber(y), tonumber(w), tonumber(h)
    def.chars[ch] = { quad = love.graphics.newQuad(x, H - y - h, w, h, W, H), w = w, h = h }
  end
  -- tinggi huruf kapital & x-height untuk penyelarasan baseline
  local H1 = def.chars["H"] or def.chars["A"]
  local xh = def.chars["x"] or def.chars["a"]
  def.capH = H1 and H1.h or 18
  def.xH = xh and xh.h or math.floor(def.capH * 0.75)
  fontDefCache[key] = def
  return def
end

return A
