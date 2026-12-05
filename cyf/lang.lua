-- Terjemahan untuk menu & UI aplikasi (bukan teks di dalam game)
local Settings = require("cyf.settings")
local L = {}

L.languages = { "id", "en" }
L.names = { id = "Bahasa Indonesia", en = "English" }

local D = {}

D.id = {
  play = "Mulai Game", settings = "Pengaturan", layout_btn = "Atur Posisi Tombol", about = "Tentang",
  quit = "Keluar", language = "Bahasa / Language", back = "< Kembali",
  pause_title = "PAUSE", resume = "Lanjutkan", restart = "Mulai Ulang", main_menu = "Menu Utama",
  settings_title = "PENGATURAN", reset_all = "Kembalikan Semua ke Default",
  cat_audio = "Audio", cat_ctrl = "Tombol & Kontrol", cat_display = "Tampilan & Performa", cat_game = "Gameplay",
  t_audio = "AUDIO", t_ctrl = "TOMBOL & KONTROL", t_display = "TAMPILAN & PERFORMA", t_game = "GAMEPLAY",
  music_vol = "Volume Musik", sfx_vol = "Volume Efek Suara",
  layout_edit = "Atur Posisi & Ukuran Tombol", opacity = "Transparansi Tombol", size_all = "Ukuran Semua Tombol",
  dir_style = "Gaya Arah", dpad = "D-Pad", stick = "Stick", vibrate = "Getar saat tombol ditekan",
  fullscreen = "Layar Penuh (Fullscreen)", fps_cap = "Batas FPS Gambar", smooth = "Penskalaan Halus",
  reduce_zoom = "Kurangi Zoom Layar", reduce_shake = "Kurangi Getar Layar", show_fps = "Tampilkan FPS",
  show_errors = "Tampilkan Pesan Error", hitbox = "Ukuran Hitbox Soul",
  layout_hint = "Seret tombol untuk memindah. Ketuk untuk memilih, lalu atur ukuran di bawah.",
  smaller = "Kecil", bigger = "Besar", reset = "Reset", done = "Selesai",
  selected = "Dipilih: ", choose = "Pilih tombol",
  about_title = "TENTANG",
  about_game = "-- Tentang Game --",
  about_game_text = "Stronger Than You (Survival) adalah fan game Undertale berupa pertarungan melawan Sans, dibuat sebagai mod Create Your Frisk oleh Brad. Port Android ini menjalankan script Lua asli mod tanpa mengubah jalannya pertarungan.",
  about_controls = "-- Kontrol --",
  about_controls_text = "D-Pad / Stick: gerakkan soul\nZ: konfirmasi / lanjut\nX: batal (ditahan = lebih pelan)\nC: menu / lewati ke credits (layar peringatan)\nH / N: mode No Heal / No Hit (layar peringatan)\nTombol II atau Back: pause",
  about_credits = "-- Kredit --",
  about_credits_text = "Undertale oleh Toby Fox\nGame oleh Brad\nAnimasi asli & sprite Sans oleh Corey Animations\nLatar oleh Torva, pose Sans oleh Boss2Gaming\nFake UI, KR & HP oleh Cezar Andrade\nGaster Blasters oleh Ally Tally\nBlue soul oleh WD200019, Green soul oleh OpticalDoom (diedit Brad)\nMusik: Stronger Than You (Steven Universe, Rebecca Sugar), versi STY oleh Alminum, cover 8-bit credits oleh bunnhunn",
  about_tech = "-- Teknologi --",
  about_tech_text = "Engine: LOVE2D (LuaJIT)\nLapisan kompatibilitas Create Your Frisk buatan sendiri. Create Your Frisk oleh RhenaudTheLukark & kontributor.\nFont menu: Pixel Operator (SIL OFL)\nBuild otomatis lewat GitHub Actions",
  about_legal = "-- Catatan --",
  about_legal_text = "Proyek penggemar non-komersial dan tidak berafiliasi dengan Toby Fox / Undertale. Hak atas semua aset tetap milik pembuat aslinya.",
  about_device = "-- Info Perangkat --",
  copy_debug = "Salin Info Debug", copied = "Tersalin!", view_log = "Lihat Log Error",
  log_title = "LOG", log_empty = "Belum ada log.",
  progress = "Statistik & Progres", progress_title = "STATISTIK",
  p_plays = "Pertarungan dimulai", p_cleared = "Sampai ending & credits", p_deaths = "Kalah (Game Over)",
  p_best = "Waktu tercepat sampai ending", p_nohit = "Tamat mode No Hit", p_noheal = "Tamat mode No Heal",
  p_credits = "Credits sudah dilihat", yes = "Ya", no = "Belum",
  view_credits = "Lihat Credits", reset_progress = "Hapus Progres", reset_confirm = "Ketuk lagi untuk menghapus",
}

D.en = {
  play = "Start Game", settings = "Settings", layout_btn = "Edit Button Layout", about = "About",
  quit = "Quit", language = "Bahasa / Language", back = "< Back",
  pause_title = "PAUSED", resume = "Resume", restart = "Restart", main_menu = "Main Menu",
  settings_title = "SETTINGS", reset_all = "Reset Everything to Default",
  cat_audio = "Audio", cat_ctrl = "Buttons & Controls", cat_display = "Display & Performance", cat_game = "Gameplay",
  t_audio = "AUDIO", t_ctrl = "BUTTONS & CONTROLS", t_display = "DISPLAY & PERFORMANCE", t_game = "GAMEPLAY",
  music_vol = "Music Volume", sfx_vol = "Sound Effects Volume",
  layout_edit = "Edit Button Position & Size", opacity = "Button Opacity", size_all = "All Buttons Size",
  dir_style = "Direction Style", dpad = "D-Pad", stick = "Stick", vibrate = "Vibrate on button press",
  fullscreen = "Fullscreen", fps_cap = "Render FPS Limit", smooth = "Smooth Scaling",
  reduce_zoom = "Reduce Screen Zoom", reduce_shake = "Reduce Screen Shake", show_fps = "Show FPS",
  show_errors = "Show Error Messages", hitbox = "Soul Hitbox Size",
  layout_hint = "Drag a button to move it. Tap to select, then change its size below.",
  smaller = "Smaller", bigger = "Bigger", reset = "Reset", done = "Done",
  selected = "Selected: ", choose = "Pick a button",
  about_title = "ABOUT",
  about_game = "-- About the Game --",
  about_game_text = "Stronger Than You (Survival) is an Undertale fan game: a fight against Sans, made as a Create Your Frisk mod by Brad. This Android port runs the mod's original Lua scripts without changing how the fight plays.",
  about_controls = "-- Controls --",
  about_controls_text = "D-Pad / Stick: move the soul\nZ: confirm / continue\nX: cancel (hold = slower)\nC: menu / skip to credits (warning screen)\nH / N: No Heal / No Hit mode (warning screen)\nII button or Back: pause",
  about_credits = "-- Credits --",
  about_credits_text = "Undertale by Toby Fox\nGame by Brad\nOriginal animation & Sans sprite sheet by Corey Animations\nBackgrounds by Torva, Sans poses by Boss2Gaming\nFake UI, KR & HP by Cezar Andrade\nGaster Blasters by Ally Tally\nBlue soul by WD200019, Green soul by OpticalDoom (edited by Brad)\nMusic: Stronger Than You (Steven Universe, Rebecca Sugar), STY version by Alminum, 8-bit credits cover by bunnhunn",
  about_tech = "-- Technology --",
  about_tech_text = "Engine: LOVE2D (LuaJIT)\nCustom Create Your Frisk compatibility layer. Create Your Frisk by RhenaudTheLukark & contributors.\nMenu font: Pixel Operator (SIL OFL)\nAutomatically built with GitHub Actions",
  about_legal = "-- Notice --",
  about_legal_text = "Non-commercial fan project, not affiliated with Toby Fox / Undertale. All asset rights belong to their original creators.",
  about_device = "-- Device Info --",
  copy_debug = "Copy Debug Info", copied = "Copied!", view_log = "View Error Log",
  log_title = "LOG", log_empty = "No log yet.",
  progress = "Stats & Progress", progress_title = "STATS",
  p_plays = "Fights started", p_cleared = "Reached the ending & credits", p_deaths = "Defeats (Game Over)",
  p_best = "Fastest time to the ending", p_nohit = "Cleared No Hit mode", p_noheal = "Cleared No Heal mode",
  p_credits = "Credits seen", yes = "Yes", no = "Not yet",
  view_credits = "Watch Credits", reset_progress = "Erase Progress", reset_confirm = "Tap again to erase",
}

function L.get()
  local c = Settings.get("lang")
  if D[c] then return c end
  return "id"
end

function L.t(key)
  local c = L.get()
  return (D[c] and D[c][key]) or D.id[key] or key
end

return L
