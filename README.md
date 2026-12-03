# Stronger Than You — port Android (Infinix Hot 9 Play)

Port mod **CYF "Stronger Than You (Survival)"** ke Android memakai **LÖVE2D (Lua)** dan
lapisan kompatibilitas CYF buatan sendiri (`cyf/`). Script Lua asli mod dipakai apa adanya
(`game/Mod/Lua`), jadi gameplay sama.

## Cara membuat APK (via GitHub)
1. Kode sudah ada di repo. Upload **game-assets.zip** (aset game: folder `game/` + `assets/`) ke root repo
   lewat *Add file > Upload files* (jangan diekstrak).
2. Buka tab **Actions** → workflow **Build Android APK** → tunggu selesai (~15–30 menit pertama).
3. Unduh **StrongerThanYou-apk** dari bagian *Artifacts* → ekstrak → pasang `StrongerThanYou.apk`
   (izinkan "Install dari sumber tidak dikenal").

Setiap `git push` ke `main` otomatis membangun APK baru. Bisa juga dijalankan manual (*Run workflow*).
Catatan: build akan gagal dengan pesan jelas selama `game-assets.zip` belum di-upload.

## Fitur
* Kontroler layar: D-Pad/Stick + tombol Z, X, C (tombol H/N muncul otomatis di layar peringatan).
* Menu Pengaturan: volume, transparansi/ukuran kontrol, gaya arah, getar, batas FPS (60/30),
  penskalaan, kurangi zoom/getar layar (aman untuk epilepsi), ukuran hitbox, tampilkan FPS/error.
* **Atur Posisi Kontrol**: seret tiap tombol, ubah ukuran, reset.
* Tombol `II` (kiri atas) atau tombol Back Android = pause.

## Kontrol
| Tombol | Fungsi |
|---|---|
| D-Pad / Stick | gerak soul |
| Z | konfirmasi / lanjut |
| X | batal (tahan = soul lebih pelan di mode normal) |
| C | menu / skip ke credits (layar peringatan) |
| H / N | mode No Heal / No Hit (layar peringatan) |

## Jika ada bug
Aktifkan **Tampilkan pesan error** (default aktif): error Lua tampil merah di atas layar.
Catatan lengkap ada di `log.txt` (folder data aplikasi). Kirim teks error itu agar mudah diperbaiki.

## Struktur
* `main.lua`, `conf.lua` — aplikasi, menu, render.
* `cyf/` — tiruan engine CYF (sprite, teks bitmap, arena, soul, peluru, audio, input sentuh).
* `game-assets.zip` → saat build diekstrak menjadi `game/Mod` (Lua/Sprites/Sounds/Audio mod),
  `game/Default` (aset bawaan CYF), dan `assets/pixel.ttf` (font menu).

## Lisensi / kredit
* Mod "Stronger Than You" dan aset: milik pembuat aslinya; Create Your Frisk oleh RhenaudTheLukark & kontributor.
* Font menu **Pixel Operator** (SIL Open Font License 1.1).
* LÖVE: zlib license.
