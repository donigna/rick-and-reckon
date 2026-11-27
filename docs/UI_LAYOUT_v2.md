# UI_LAYOUT.md v2 — Layout A, kanvas 1920×1080

Menggantikan v1. Perubahan: (1) layout Battle pindah dari "sandwich" (panel musuh dan pemain selebar layar) ke **Layout A**: HUD di atas, relic di kiri, meja di tengah, kolom info di kanan, tombol di bawah; (2) semua layar mengikuti satu sistem ukuran; (3) font menjadi **33 / 44 / 66** agar proporsinya sama dengan desain 1280×720 (lihat bagian 2); (4) Settings memakai posisi tetap (tidak bergeser saat CRT dinyalakan).

Kanvas virtual **1920×1080** (push.lua, letterbox). Format rect `{x, y, w, h}`. Semua rect ada di `ui/layout.lua`; `states/*.lua` hanya membaca dari sana. Angka di dokumen ini sudah diperiksa otomatis: tidak ada rect yang beririsan atau keluar layar.

---

## 1. Aturan global

| Aturan | Nilai |
|---|---|
| Margin luar layar | 36 px |
| Jarak antar panel (gutter) | 24 px |
| Grid | kelipatan 12 px |
| Padding dalam panel | 12 - 24 px |
| Tinggi minimum tombol | 72 px |
| Jarak minimum antar tombol | 24 px |
| Border panel | 3 px, sudut bertangga (`ui/button_style`) |
| Latar | felt polos di semua layar; garis tengah dan lengkung sudut meja **hanya di area Table layar Battle** |
| Teks | label di baris sendiri di atas bar; angka di DALAM bar; tidak ada teks yang menimpa elemen lain |
| Teks terlalu panjang | bungkus, lalu kecilkan satu tingkat, lalu potong dengan "..." (tooltip menampilkan teks penuh) |
| Karakter | hanya ASCII di teks UI |
| Layering | satu-satunya elemen yang boleh menimpa elemen lain: tooltip, teks melayang, highlight seleksi, popup dropdown, overlay Bust/Perfect |

## 2. Tipografi (m6x11plus)

Hanya kelipatan 11, hanya tiga ukuran:

| Peran | Ukuran | Konstanta | Untuk |
|---|---|---|---|
| S | 33 | `Layout.FS_SM` | label, isi bar, deskripsi, harga, tooltip, tombol sekunder |
| M | 44 | `Layout.FS_MD` | judul layar, nama relic, tombol utama, angka skor |
| L | 66 | `Layout.FS_LG` | angka utama (Bust Chance), judul Victory/Game Over, logo |

Perkiraan lebar per karakter: S ≈ 18 px, M ≈ 24 px, L ≈ 36 px. Selalu ukur dengan `font:getWidth` dan bungkus dengan `font:getWrap`. Ukuran lama 22/33/44 tidak dipakai lagi: di 1080p teks 22 px tampak kecil dibanding panel yang dirancang untuk proporsi 720p.

## 3. Komponen bersama

| Komponen | Ukuran |
|---|---|
| Kartu di Table | 150×210 |
| Kartu pilihan (Reward, Shop) | 360×510 |
| Kartu relic (Relic Pick, Elite Reward) | 480×540 |
| Kartu mini (picker dek) | 96×135 |
| Ikon relic | 84×84 |
| Tombol utama (HIT, STAND) | 330×108 |
| Tombol sekunder | 240×84 |
| Tombol standar | lebar sama dengan item, tinggi 72 - 84 |
| Tooltip | lebar maks 480, teks S, muncul 0.15 detik setelah hover, dibalik di dekat tepi layar, selalu paling atas |

Isi kartu: nilai di pojok kiri atas dan chips di kanan atas (M di kartu pilihan, S di kartu Table), ikon di tengah, nama (S, uppercase, maks 2 baris), efek (S, maks 3 baris; "+1 MULT" dan "EXHAUST" di baris terpisah).

---

## 4. Battle (Layout A)

```
y  24   [ Player HUD ][  Center HUD  ][ Enemy HUD ]            h 132
y 192   [Relics][        TABLE         ][ Intent  ]            h 480
        [      ][                      ][ Bust %  ]
        [      ][ Score (y 696)        ][ Log     ]
y 864   [Draw][   Peek  HIT  STAND  Down   ][Discard]          h 180
```

```lua
Battle = {
  hudPlayer    = {36, 24, 600, 132},
  hudCenter    = {660, 24, 600, 132},
  hudEnemy     = {1284, 24, 600, 132},
  relics       = {36, 192, 216, 648},
  table        = {276, 192, 1224, 480},
  score        = {276, 696, 1224, 144},
  intent       = {1524, 192, 360, 168},
  bust         = {1524, 384, 360, 168},
  log          = {1524, 576, 360, 264},
  drawPile     = {36, 864, 192, 180},
  discard      = {1692, 864, 192, 180},
  btnPeek      = {354, 888, 240, 84},
  btnHit       = {618, 876, 330, 108},
  btnStand     = {972, 876, 330, 108},
  btnSendDown  = {1326, 888, 240, 84},
  playerBar    = {48, 78, 396, 48},
  blockBadge   = {468, 78, 156, 48},
  enemyBar     = {1296, 78, 576, 48},
}
```

### Isi tiap region

| Region | Isi |
|---|---|
| **hudPlayer** | Nama "YOU" (S) di y 36; `playerBar` dengan "70 / 70" di dalam bar; `blockBadge` ("BLOCK 4", abu-abu redup bila 0) |
| **hudCenter** | "FLOOR 3 / 8" (M, tengah) di y 36; "GOLD 67" (S) di y 96 |
| **hudEnemy** | Nama musuh (S) di y 36; `enemyBar` dengan "44 / 44" di dalam bar |
| **relics** | Judul "RELICS" (S) y 204; ikon 84×84 mulai y 240, jarak 12, maksimal 6 (ujung bawah y 804); nama dan efek di tooltip |
| **table** | "TABLE" (S) di pojok kiri atas; kartu 150×210 rata tengah, `step = min(168, (1224 - 150) / (n - 1))` (10 kartu: step ≈ 119, nilai di pojok kiri atas tetap terlihat); felt dan dekorasi hanya di sini |
| **score** | 3 kolom lebar 408: kiri `TOTAL 17 / 21` (M) dan `BUST LIMIT 21` (S); tengah `23 x 3` (M) dan `CHIPS x MULT` (S); kanan `= 69` (M, rata kanan) dan `DAMAGE PREVIEW` (S) |
| **intent** | "INTENT" (S) y 204; ikon 72×72 di `(1536, 246)` dan teks `ATTACK 13` (M) di x 1620; baris S "-9 AFTER BLOCK" di y 324 (opsional) |
| **bust** | "BUST CHANCE" (S) y 396; persen (L) y 438; bar `{1536, 516, 336, 18}`; warna hijau < 15%, kuning 15 - 35%, merah > 35%, **ditambah teks** (jangan hanya warna) |
| **log** | "SCORE LOG" (S) y 588; maksimal **5 baris termasuk "+N MORE"** (S, 36 px per baris) mulai y 636; diperbarui tiap kartu ditarik; saat Stand, baris muncul satu per satu. Menggantikan overlay Score Breakdown (tidak ada lagi panel yang menimpa meja) |
| **drawPile** | Punggung kartu, "DRAW" (S) dan jumlah (M); klik membuka daftar sisa kartu (kartu mini, dikelompokkan, tanpa urutan acak) |
| **discard** | "DISCARD" (S) satu baris, jumlah (M) |
| **tombol** | HIT dan STAND utama (M); PEEK ("PEEK (2)") dan SEND DOWN sekunder (S). SEND DOWN aktif hanya bila punya Loaded Dice dan sudah Peek. Nonaktif: abu-abu |

Jarak tombol 24 px; empat tombol membentuk satu grup yang pusatnya tepat di x = 960. Hotkey: H = Hit, S = Stand, P = Peek.

### Status dan overlay (di area Table)

| Status | Tampilan |
|---|---|
| Bust | "BUST!" (L, merah) di tengah Table + tint merah tipis, 1 detik |
| Perfect | "PERFECT x3" (L, emas) di tengah Table |
| Stand | Angka damage besar melayang dari Table; Log memutar baris satu per satu |
| Giliran musuh | Banner "ENEMY TURN" (M) di atas Table; tombol nonaktif |

---

## 5. Map

```lua
Map = {
  header       = {0, 0, 1920, 144},
  viewport     = {0, 144, 1920, 828},
  footer       = {0, 972, 1920, 108},
  hpBar        = {36, 48, 420, 48},
  floorText    = {660, 42, 600, 60},
  gold         = {1524, 48, 360, 48},
  legend       = {36, 996, 1056, 60},
  hint         = {1344, 1002, 540, 48},
}
```

Viewport peta = `{0, 144, 1920, 828}` (di-scissor). Header: HP bar, "FLOOR 3 / 8" (M), gold (S) dan ikon relic kecil. Footer: legenda 5 chip (`F FIGHT`, `E ELITE`, `$ SHOP`, `R REST`, `B BOSS`) dan petunjuk "WHEEL / DRAG / UP-DOWN". Hapus baris "Path history" dari header.

Parameter (`data/config.json` → `ui.map`): `headerHeight 144`, `footerHeight 108`, `nodeRadius 48`, `bossNodeRadius 66`, `laneGap 270`, `floorGap 225`, `marginTop 150`, `marginBottom 150` (padding atas dan bawah terpisah, lihat `ui/map_layout.lua`). Lantai 1 di bawah, Boss di atas, kamera memusatkan posisi pemain. Tooltip node: lebar maks 480, dibalik di tepi layar.

## 6. Relic Pick dan Elite Reward

```lua
RelicPick = {
  title        = {360, 72, 1200, 66},
  card1        = {180, 240, 480, 540},
  card2        = {720, 240, 480, 540},
  card3        = {1260, 240, 480, 540},
  take1        = {180, 810, 480, 84},
  take2        = {720, 810, 480, 84},
  take3        = {1260, 810, 480, 84},
}
```

Kartu relic 480×540: ikon 144×144 di atas (y + 36), nama (M, maks 2 baris), efek (S, maks 5 baris). Tombol TAKE satu per kartu; hotkey 1 / 2 / 3. Elite Reward memakai layout yang sama:

```lua
EliteReward = {
  title        = {360, 48, 1200, 66},
  coins        = {360, 120, 1200, 48},
  card1        = {180, 240, 480, 540},
  card2        = {720, 240, 480, 540},
  card3        = {1260, 240, 480, 540},
  take1        = {180, 810, 480, 84},
  take2        = {720, 810, 480, 84},
  take3        = {1260, 810, 480, 84},
}
```

Judul "ELITE REWARD" (M), baris koin (S) di bawahnya.

## 7. Reward (3 kartu)

```lua
Reward = {
  gold         = {36, 36, 300, 48},
  title        = {360, 36, 1200, 66},
  subtitle     = {360, 108, 1200, 48},
  deck         = {1584, 36, 300, 48},
  card1        = {360, 210, 360, 510},
  card2        = {780, 210, 360, 510},
  card3        = {1200, 210, 360, 510},
  take1        = {360, 744, 360, 84},
  take2        = {780, 744, 360, 84},
  take3        = {1200, 744, 360, 84},
  skip         = {720, 912, 480, 84},
}
```

Kartu pilihan 360×510. Judul "VICTORY" (M) dan subjudul "CHOOSE A CARD" (S). `deck` berisi "DECK 13" (S, rata kanan). Tidak ada elemen yang menimpa kartu.

## 8. Shop

```lua
Shop = {
  gold         = {36, 36, 360, 48},
  title        = {660, 36, 600, 60},
  leave        = {1644, 24, 240, 72},
  item1        = {168, 156, 360, 510},
  item2        = {576, 156, 360, 510},
  item3        = {984, 156, 360, 510},
  item4        = {1392, 156, 360, 510},
  price1       = {168, 678, 360, 36},
  price2       = {576, 678, 360, 36},
  price3       = {984, 678, 360, 36},
  price4       = {1392, 678, 360, 36},
  buy1         = {168, 726, 360, 72},
  buy2         = {576, 726, 360, 72},
  buy3         = {984, 726, 360, 72},
  buy4         = {1392, 726, 360, 72},
  removePanel  = {540, 846, 840, 144},
  removeBtn    = {1116, 882, 240, 72},
}
```

Empat item (3 kartu dan 1 relic) berukuran sama 360×510. Harga satu baris ("45 GOLD", S) di bawah item. BUY nonaktif bila gold kurang; item terbeli diganti "SOLD". Relic menampilkan ikon 144×144, nama (M), efek (S). Panel Remove Card: kiri "REMOVE A CARD" (M) dan harga (S), kanan tombol REMOVE.

Mode Remove Card: overlay penuh berisi grid kartu mini 96×135 (12 kolom, jarak 18, scroll vertikal) di `{36, 168, 1848, 744}`, tooltip menampilkan detail kartu; tombol REMOVE (harga) `{720, 936, 480, 84}` dan CANCEL `{1224, 936, 300, 84}`.

## 9. Rest

```lua
Rest = {
  gold         = {36, 36, 300, 48},
  title        = {360, 48, 1200, 66},
  hpBar        = {600, 156, 720, 48},
  healPanel    = {324, 264, 600, 450},
  upgradePanel = {996, 264, 600, 450},
  healBtn      = {324, 738, 600, 84},
  upgradeBtn   = {996, 738, 600, 84},
}
```

HEAL: "+21 HP" dan pratinjau "49 -> 70". UPGRADE: "+6 CHIPS, 1X PER CARD". Picker upgrade: overlay dengan grid kartu mini (8 kolom, jarak 24, scroll vertikal), BACK `{36, 36, 240, 72}`.

## 10. Menu

```lua
Menu = {
  logo         = {360, 180, 1200, 90},
  start        = {720, 450, 480, 96},
  settings     = {720, 570, 480, 96},
  quit         = {720, 690, 480, 96},
  version      = {36, 1008, 360, 36},
}
```

Logo (L), tiga tombol 480×96 jarak 24, versi (S) di pojok kiri bawah.

## 11. Settings

```lua
Settings = {
  panel        = {240, 150, 1440, 780},
  title        = {240, 168, 1440, 66},
  resolution   = {276, 264, 660, 84},
  fullscreen   = {276, 372, 660, 84},
  crtToggle    = {276, 480, 420, 84},
  crtReset     = {720, 480, 216, 84},
  note         = {276, 588, 660, 72},
  slider1      = {984, 264, 660, 108},
  slider2      = {984, 396, 660, 108},
  slider3      = {984, 528, 660, 108},
  slider4      = {984, 660, 660, 108},
  back         = {660, 810, 600, 84},
}
```

Dua kolom di dalam satu panel. Kiri: resolusi (dropdown), fullscreen, toggle CRT dan RESET CRT, catatan "VIRTUAL 1920 x 1080, LETTERBOXED". Kanan: 4 slider CRT. **Posisi semua elemen tetap**: bila CRT dimatikan, slider hanya diredupkan dan tidak bisa digeser, BACK tidak berpindah. Popup dropdown muncul di bawah baris Resolusi dan boleh menimpa baris di bawahnya (pengecualian layering).

## 12. Victory / Game Over

```lua
EndScreen = {
  panel        = {420, 150, 1080, 720},
  title        = {420, 168, 1080, 66},
  floor        = {480, 306, 960, 48},
  gold         = {480, 360, 960, 48},
  deck         = {480, 414, 960, 48},
  seed         = {480, 468, 960, 48},
  relicsRow    = {480, 534, 960, 84},
  newRun       = {600, 738, 360, 84},
  menuBtn      = {990, 738, 360, 84},
}
```

Judul (L); lima baris ringkasan (S, jarak 54): Floor, Gold, Deck, Seed, dan baris ikon relic; tombol NEW RUN dan MENU.

---

## 13. Pemeriksaan otomatis (`tests/layout_test.lua`)

- Tidak ada dua rect "terpisah" yang beririsan di layar yang sama; semua rect anak berada di dalam rect induknya; semua rect berada dalam `{0, 0, 1920, 1080}`.
- Teks: untuk setiap string yang dirender, `getWidth <= lebar kotak - 2 × padding` setelah wrap. Kasus ekstrem wajib: nama musuh "THE HOUSE" dan "LOAN SHARK" di hudEnemy; "UNDERDOG BADGE" di kartu relic; "GOLDEN TICKET" di kartu pilihan; 10 kartu di Table; damage 4 digit; Intent terpanjang; Score Log lebih dari 5 baris (tampil "+N MORE"); Shop dengan gold kurang; tooltip di sudut layar.
- Ukuran font: setiap `Theme.setFont(size, ...)` memakai `size ∈ {33, 44, 66}`.
- Dekorasi meja (garis tengah, lengkung sudut) hanya digambar di area Table pada Battle.
- Posisi grup tombol Battle: pusat x = 960 ± 1.
- F2 menggambar semua rect; F3 menyimpan screenshot ke `tmp/`; `love . --snapshot` menghasilkan `tmp/contact_sheet.png`.

## 14. Perubahan dari kode saat ini (checklist migrasi)

- [ ] `Layout.FS_SM/MD/LG` = 33 / 44 / 66; ganti semua pemanggilan `Theme.setFont`
- [ ] Battle: buang panel musuh dan pemain selebar layar; pakai rect pada bagian 4; hapus overlay Score Breakdown (diganti Score Log di kolom kanan)
- [ ] Battle: HP/Block bar memakai `playerBar`, `blockBadge`, `enemyBar` (bukan komponen tanpa koordinat)
- [ ] Battle: empat tombol dengan jarak 24 dan pusat x = 960
- [ ] Map: header 144, footer 108, hapus "Path history", legenda di footer, parameter `ui.map` baru
- [ ] Shop: item disusun mendatar (bagian 8); perbaiki tumpang tindih deskripsi relic dengan tombol BUY
- [ ] Settings: layout dua kolom dengan posisi tetap
- [ ] Menu, Rest, Reward, Relic Pick, Elite Reward, Victory/Game Over: ikuti rect di dokumen ini
- [ ] Latar semua layar: felt polos (tanpa garis tengah dan lengkung sudut)
- [ ] Tambahkan `tests/layout_test.lua` (bagian 13) ke `tests/run.lua`
- [ ] `love . --snapshot` lalu periksa `tmp/contact_sheet.png`