# UI_LAYOUT.md — Tata Letak UI Risk & Reckon (v1)

Spesifikasi tata letak semua layar. Kanvas virtual **1280×720** (push.lua, letterbox). Semua angka dalam piksel virtual, format `{x, y, w, h}`. Letakkan semua rect di `ui/layout.lua`; layar hanya membaca dari sana (tidak ada koordinat absolut di `states/*.lua`).

---

## 1. Aturan global

| Aturan | Nilai |
|---|---|
| Margin luar layar | 24 px |
| Jarak antar panel (gutter) | 16 px |
| Grid | kelipatan 8 px |
| Padding dalam panel | 8 - 16 px |
| Tinggi minimum tombol | 48 px |
| Jarak minimum antar tombol | 16 px |
| Dekorasi meja (felt, sudut) | hanya layar Battle, selalu di bawah konten |
| Teks | label SELALU di baris sendiri di atas bar; angka di DALAM bar; tidak ada teks yang menimpa elemen lain |
| Teks terlalu panjang | bungkus (wrap) dulu, lalu kecilkan satu tingkat font, lalu potong dengan "..." dan tampilkan penuh di tooltip |
| Karakter | hanya ASCII di teks UI (tidak ada emoji atau panah Unicode; font tidak memiliki glyph-nya) |

## 2. Tipografi (m6x11plus)

Font piksel ini hanya tajam pada ukuran **kelipatan 11**. Pakai tepat tiga ukuran, tidak ada yang lain:

| Peran | Ukuran | Untuk |
|---|---|---|
| S | 22 | label, isi bar, deskripsi, harga, tooltip |
| M | 33 | judul layar, teks tombol besar, nama kartu/relic di layar pilihan |
| L | 44 | angka utama (Bust Chance, judul Victory/Game Over, logo menu) |

Perkiraan lebar: S ≈ 12 px per karakter, M ≈ 18, L ≈ 24. Selalu ukur dengan `font:getWidth` dan bungkus dengan `font:getWrap`, jangan menebak.

## 3. Komponen bersama

| Komponen | Ukuran |
|---|---|
| Kartu di Table | 100×140 |
| Kartu pilihan (Reward, Shop) | 240×340 |
| Kartu mini (daftar dek, picker upgrade) | 64×90 |
| Ikon relic | 56×56 |
| Tombol utama | 220×72 |
| Tombol sekunder | 160×56 |
| Tombol standar (TAKE, BUY, dst.) | lebar sama dengan item, tinggi 48 - 56 |
| Panel | border 2 px, sudut bertangga (ui/button_style), warna opaque |
| Tooltip | lebar maks 320, teks S, muncul 0.15 detik setelah hover, dibalik (flip) bila mendekati tepi layar, selalu di atas semua elemen |

Isi kartu (semua ukuran): nilai di pojok kiri atas dan chips di kanan atas (M di kartu pilihan, S di kartu Table), ikon di tengah, nama (S, uppercase, bungkus maks 2 baris), efek (S, maks 3 baris; "+1 MULT" dan "EXHAUST" selalu di baris terpisah).

---

## 4. Layar Battle

```
y 16    [ HUD: Player | Center | Enemy ]                    h 88
y 128   [Relics][        TABLE         ][Intent ]           h 432
        [      ][                      ][Bust % ]
        [      ][ Score panel (y 464)  ][ Log   ]
y 576   [Draw][  Peek  HIT  STAND  Down ][Discard]          h 120
```

### Rect (Lua)

```lua
Battle = {
  hudPlayer  = {24,   16, 400, 88},
  hudCenter  = {440,  16, 400, 88},
  hudEnemy   = {856,  16, 400, 88},
  relics     = {24,  128, 144, 432},
  table      = {184, 128, 816, 320},
  score      = {184, 464, 816,  96},
  intent     = {1016,128, 240, 112},
  bust       = {1016,256, 240, 112},
  log        = {1016,384, 240, 176},
  drawPile   = {24,  576, 128, 120},
  discard    = {1128,576, 128, 120},
  btnPeek    = {236, 592, 160,  56},
  btnHit     = {412, 584, 220,  72},
  btnStand   = {648, 584, 220,  72},
  btnSendDown= {884, 592, 160,  56},
}
```

### Isi tiap region

| Region | Isi (urut dari atas) |
|---|---|
| **hudPlayer** | Baris nama "YOU" (S) di y 24; bar HP `{32,52,284,32}` dengan "70 / 70" di dalam bar; badge Block `{332,52,84,32}` ("BLOCK 4"; abu-abu redup bila 0) |
| **hudCenter** | "FLOOR 3 / 8" (M, tengah) di y 24; "GOLD 67" (S) di y 64 |
| **hudEnemy** | Nama musuh (S) di y 24; bar HP `{864,52,384,32}` dengan "44 / 44" di dalam bar |
| **relics** | Judul "RELICS" (S); ikon 56×56 ditumpuk vertikal, jarak 8 (maks 6); nama dan efek di tooltip |
| **table** | Judul "TABLE" (S) pojok kiri atas; kartu 100×140 rata tengah horizontal, `step = min(112, (816-100) / (n-1))` (10 kartu: step ≈ 80, nilai di pojok kiri atas tetap terlihat); felt hijau + dekorasi hanya di sini |
| **score** | 3 kolom lebar 272: kiri `TOTAL 17 / 21` (M) + `BUST LIMIT 21` (S); tengah `23 x 3` (M) + `CHIPS x MULT` (S); kanan `= 69` (M, rata kanan) + `DAMAGE PREVIEW` (S) |
| **intent** | Judul "INTENT" (S) y 136; ikon 48×48 `{1024,168}` + teks `ATTACK 13` (M) di x 1080; baris S "-9 AFTER BLOCK" di y 216 (opsional) |
| **bust** | Judul "BUST CHANCE" (S) y 264; angka persen (L) y 292; bar tipis `{1024,344,224,12}`; warna: hijau < 15%, kuning 15 - 35%, merah > 35% (tambah teks, jangan hanya warna) |
| **log** | Judul "SCORE LOG" (S) y 392; maksimal 5 baris (S, 24 px per baris) mulai y 424, lalu "+N MORE" bila lebih; diperbarui setiap kartu ditarik, dan jadi Score Breakdown saat Stand (baris muncul satu per satu) |
| **drawPile** | Kotak punggung kartu, "DRAW" (S) dan jumlah (M); klik membuka daftar sisa kartu (lihat bagian 9) |
| **discard** | "DISCARD" (S) dalam SATU baris (lebar 128 cukup), jumlah (M) |
| **tombol** | HIT dan STAND: utama (hijau). PEEK diberi sisa charge: "PEEK (2)"; SEND DOWN hanya aktif bila punya Loaded Dice dan sudah Peek. Tombol nonaktif: abu-abu, teks redup |

### Status dan overlay (di dalam region Table)

| Status | Tampilan |
|---|---|
| Bust | Teks "BUST!" (L, merah) di tengah Table + tint merah tipis, 1 detik |
| Perfect | "PERFECT x3" (L, emas) di tengah Table |
| Stand | Angka damage besar melayang naik dari Table; Log memutar baris satu per satu |
| Giliran musuh | Banner kecil "ENEMY TURN" (M) di atas Table; tombol nonaktif |
| Kartu spesial ditarik | Kilas singkat pada kartu (Eraser: kartu sebelumnya bergeser keluar) |

Shortcut keyboard: H = Hit, S = Stand, P = Peek.

---

## 5. Layar Map

| Region | Rect |
|---|---|
| Header | `{0, 0, 1280, 96}`: kiri bar HP `{24,32,280,32}`; tengah "FLOOR 3 / 8" (M); kanan "GOLD 67" (S) + ikon relic kecil |
| Viewport peta | `{0, 96, 1280, 552}` (di-scissor) |
| Footer | `{0, 648, 1280, 72}`: kiri legenda 5 chip `F FIGHT`, `E ELITE`, `$ SHOP`, `R REST`, `B BOSS` (S); kanan "WHEEL / DRAG / UP-DOWN" (S) |

Parameter peta: radius node 32 (Boss 44), jarak lajur 180, jarak lantai 150, padding atas dan bawah 100 (terpisah, lihat `ui/map_layout.lua`), lantai 1 di bawah dan Boss di atas, kamera otomatis memusatkan posisi pemain. Hapus baris "Path: ..." dari header (tidak berguna). Tooltip node: lebar maks 320, flip di tepi layar.

## 6. Relic Pick dan Elite Reward (3 relic)

| Elemen | Rect |
|---|---|
| Judul "CHOOSE YOUR STARTING RELIC" (M) | tengah, y 64 |
| 3 kartu relic | `{120,160,320,360}`, `{480,160,320,360}`, `{840,160,320,360}` |
| Isi kartu | ikon 96×96 di atas tengah; nama (M, maks 2 baris); efek (S, maks 5 baris) |
| Tombol TAKE | `{120,540,320,56}`, `{480,540,320,56}`, `{840,540,320,56}`; hotkey 1 / 2 / 3 |

Elite Reward memakai layout yang sama dengan judul "ELITE REWARD" dan teks koin di bawah judul.

## 7. Reward (3 kartu)

| Elemen | Rect |
|---|---|
| Judul "VICTORY" (M) + subjudul "CHOOSE A CARD" (S) | tengah, y 40 dan 88 |
| 3 kartu pilihan | `{240,140,240,340}`, `{520,140,240,340}`, `{800,140,240,340}` |
| Tombol TAKE (satu per kartu) | `{240,496,240,56}`, `{520,496,240,56}`, `{800,496,240,56}` |
| Tombol SKIP (+10 GOLD) | `{480,608,320,56}` |
| Gold | `{24,24}` (S); jumlah kartu di dek di pojok kanan atas `DECK 13` (S) |

## 8. Shop

| Elemen | Rect |
|---|---|
| Header | `{0,0,1280,80}`: kiri "GOLD 67" (M); tengah "SHOP" (M); kanan tombol LEAVE `{1096,16,160,48}` |
| 4 item (3 kartu + 1 relic), ukuran sama 240×340 | x = 112, 384, 656, 928; y = 104 |
| Harga | di bawah item, satu baris ("45 GOLD", S), `y 452`, tengah |
| Tombol BUY | `{x, 484, 240, 48}`; nonaktif bila gold kurang; item terbeli diganti teks "SOLD" |
| Panel Remove Card | `{360,564,560,96}`: kiri "REMOVE A CARD" (S) + harga; kanan tombol REMOVE `{728..888, 588, 160, 48}` |

Relic di slot ke-4 menampilkan ikon 96×96, nama (M) dan efek (S). Tidak ada elemen yang saling menimpa: item, harga, tombol, dan panel Remove masing-masing punya baris sendiri.

## 9. Rest

| Elemen | Rect |
|---|---|
| Judul "REST SITE" (M) | tengah, y 48 |
| Bar HP | `{400,104,480,32}` |
| Panel HEAL | `{216,176,400,300}` (isi: "+21 HP", pratinjau "49 -> 70") |
| Panel UPGRADE | `{664,176,400,300}` (isi: "+6 CHIPS, 1X PER CARD") |
| Tombol aksi | `{216,492,400,56}`, `{664,492,400,56}` |

Picker upgrade: overlay penuh dengan grid kartu mini 64×90, 8 kolom, scroll vertikal; tombol BACK `{24,24,160,48}`.

## 10. Menu, Settings, Victory, Game Over

| Layar | Elemen |
|---|---|
| **Menu** | Logo (L) tengah y 150; tombol START RUN, SETTINGS, QUIT masing-masing `320×64`, rata tengah, mulai y 300, jarak 16; versi game (S) di `{24,674}` |
| **Settings** | Panel `{320,140,640,440}`; baris tinggi 72: Resolusi (panah kiri/kanan + teks "1920 x 1080"), Fullscreen (toggle), catatan "VIRTUAL 1280 x 720, LETTERBOXED" (S); tombol BACK `{440,500,400,56}` |
| **Victory / Game Over** | Panel `{280,120,720,420}`; judul (L) di atas; 5 baris ringkasan (S, jarak 36): Floor, Gold, Deck, Relics (ikon 56×56), Seed; tombol NEW RUN `{400,480,240,56}` dan MENU `{660,480,240,56}` |

## 11. Tambahan kecil yang disarankan

| Fitur | Alasan |
|---|---|
| Klik Draw Pile membuka daftar kartu tersisa (kartu mini, dikelompokkan dan diurutkan, TANPA urutan acak) | Pemain bisa memverifikasi angka Bust Chance sendiri; sesuai pilar "readable" |
| Esc membuka pause (Resume, Settings, Quit to menu) di semua layar run | Pemain tidak terjebak di tengah run |

## 12. Aturan verifikasi (untuk layout_test)

- Tidak ada dua rect "terpisah" yang beririsan; tidak ada rect di luar `{0,0,1280,720}`.
- Semua teks lolos `getWidth <= lebar kotak - 2 * padding` setelah wrap.
- Kasus ekstrem wajib diuji: 10 kartu di Table, nama relic dan kartu terpanjang, damage 4 digit, Intent terpanjang, Score Log 12 baris (tampil 5 + "+N MORE"), Shop dengan gold kurang, tooltip di sudut layar.
- F2 menggambar semua rect region/widget; F3 menyimpan screenshot ke `tmp/`.
