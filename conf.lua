-- Konfigurasi LÖVE
function love.conf(t)
  t.identity = "cyf_sty"            -- folder penyimpanan (settings, layout kontrol)
  t.version = "11.5"
  t.console = false
  t.window.title = "Stronger Than You (Android)"
  t.window.width = 1280
  t.window.height = 720
  t.window.resizable = false
  t.window.fullscreen = false
  t.window.fullscreentype = "desktop"
  t.window.vsync = 1
  t.window.msaa = 0
  t.window.depth = nil
  t.window.stencil = true           -- dibutuhkan untuk mask (tulang di dalam arena)
  t.window.usedpiscale = true
  t.modules.physics = false
  t.modules.video = false
  t.modules.thread = false
  t.modules.joystick = true
  t.modules.touch = true
  t.audio.mixwithsystem = false
end
