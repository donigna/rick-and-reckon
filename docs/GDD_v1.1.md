# Game Design Document (GDD)
## Working Title: *Risk & Reckon*
**Versi:** 1.1 | **Engine:** LÖVE (Love2D 11.x) | **Bahasa:** Lua | **Target:** MVP playable dalam 21 hari (3 minggu)

> **Status angka:** Semua angka (HP, chips, harga) di dokumen ini adalah **nilai awal** untuk di-tuning lewat simulator headless (lihat bagian 9). Yang dikunci adalah **aturan**, bukan angkanya.

---

## 0. Changelog v1.0 → v1.1

| # | Masalah di v1.0 | Perbaikan di v1.1 |
|---|---|---|
| 1 | Kartu spesial upgrade murni tanpa harga | Tiap kartu wajib lolos "Uji Kapan Saya TIDAK Mau Kartu Ini" (bagian 5.2) |
| 2 | Sistem Mult tidak konsisten, urutan hitung tidak ada | Satu **Score Pipeline** resmi dengan 4 tahap (bagian 4) |
| 3 | Angka tidak seimbang (Lucky Seven terlalu kuat, Underdog/Loaded Dice lemah) | Relic dihitung ulang dan 2 relic didesain ulang (bagian 6) |
| 4 | Keputusan hit/stand datar | Ditambah **Guard (Block)**, **Peek**, mekanik musuh yang menyerang Bust Limit, dan **Bust Chance** tampil di UI |
| 5 | Data inti hilang (dek, HP, musuh, ekonomi, map) | Dilengkapi (bagian 3, 7, 8) |
| 6 | Aturan ambigu (Extended Limit, Helmet, Eraser, Glass, Ace) | Semua diputuskan di tabel **Rule Clarifications** (bagian 3.5) |
| 7 | Inkonsistensi dokumen (8 kartu spesial, `bump`, reward UI) | Dikoreksi: 6 kartu spesial, `bump` dibuang, reward screen masuk roadmap |
| 8 | Scope 14 hari terlalu optimis | Roadmap 21 hari dengan milestone gate dan daftar potongan (bagian 11) |
| 9 | Arsitektur belum memisahkan data dan state | Definisi kartu vs instance, core logic bebas `love.*`, simulator headless (bagian 9) |

---

## 1. Executive Summary & Vision

### 1.1 Core Concept
*Risk & Reckon* adalah **Deckbuilder Roguelike / Push-Your-Luck**. Pemain menarik kartu mendekati target 21 tanpa *bust* (ala Blackjack), lalu skor dihitung dengan `Chips × Mult` (ala Balatro) untuk melukai musuh, di atas peta bercabang (ala Slay the Spire).

### 1.2 Design Pillars
1. **High Risk, High Reward.** Setiap Hit harus terasa seperti taruhan yang bisa dihitung. Pemain melihat peluang bust, bukan menebak buta.
2. **Synergy Building.** Relic dan kartu khusus saling mengalikan, tapi setiap kekuatan punya harga.
3. **Readable & Fast.** Satu turn selesai dalam 10–20 detik. UI statis, bersih, dan memperlihatkan rincian skor.
4. **Setiap keputusan punya alternatif.** Selalu ada pilihan aman (Stand + Guard) yang layak, bukan sekadar pilihan "jelas lebih baik".

### 1.3 Scope Statement
MVP = **1 Act, 8 lantai, 1 Boss, 12 kartu awal, 16 jenis kartu, 6 relic**. Semua di luar itu masuk backlog (bagian 12).

---

## 2. Game Loop

### 2.1 Run Loop
```
[ START RUN ] -> [ PILIH 1 dari 3 RELIC AWAL ] -> [ MAP ]
                                                    |
                                                    v
                                              [ ENTER NODE ]
                                          /                    \
                                   [ FIGHT / BOSS ]         [ SHOP / REST ]
                                          |                       |
                                    [ REWARD SCREEN ]             |
                                          \                      /
                                           v                    v
                                             [ MAP (lantai +1) ]
                                                    |
                              Boss kalah -> [ VICTORY ]   HP 0 -> [ GAME OVER ]
```

### 2.2 Battle Loop (urutan resmi)

**Persiapan battle**
1. Semua kartu dek dikembalikan ke Draw Pile dan dikocok. Hand/Table kosong.
2. Musuh menampilkan **Intent** pertamanya.
3. Event: `onBattleStart`. Peek charges direset ke 2.

**Turn Pemain**
1. Reset: `Total Value = 0`, `Chips = 0`, `Mult = 1`, `Block = 0`. Event: `onTurnStart`. Efek debuff dari musuh (mis. Squeeze) diterapkan.
2. Pemain boleh melakukan aksi berulang:
   - **HIT**: tarik kartu teratas Draw Pile ke Table. Event `onDraw`. Hitung ulang Total Value. Jika `Total Value > Bust Limit` maka **BUST** (lihat 2.3).
   - **PEEK**: lihat kartu teratas Draw Pile tanpa menariknya. Biaya: 1 Peek charge (2 charge per battle).
   - **STAND**: akhiri turn dengan menyerang (lihat 2.4). Syarat: minimal 1 kartu di Table.
3. Batas Table: maksimal **10 kartu**. Setelah itu HIT dinonaktifkan.

**Turn Musuh** (hanya jika musuh masih hidup)
1. Musuh menjalankan Intent yang sudah ditampilkan. Damage dikurangi `Block` dulu, sisanya mengurangi HP Player.
2. Musuh memilih Intent berikutnya sesuai pola dan menampilkannya.

**Clean Up**
1. Roll Glass Card (lihat 5.3), lalu semua kartu di Table pindah ke Discard Pile (kecuali yang *Exhaust*).
2. Kembali ke Turn Pemain.

### 2.3 Bust
- Damage turn ini = **0**, Block = **0**, tidak ada Coins dari Golden Ticket.
- Turn pemain berakhir otomatis, turn musuh tetap berjalan.
- Glass Card di Table tetap di-roll untuk hancur.
- Event `onBust` dipicu sebelum bust diselesaikan (relic seperti Safety Helmet bisa membatalkannya).

### 2.4 Stand
1. Jalankan **Score Pipeline** (bagian 4) untuk mendapat `Damage`.
2. Berikan `Block = floor(Total Value / 4)` (**Guard**). Block hanya berlaku di turn musuh berikutnya.
3. Kurangi HP musuh sebesar `Damage`. Jika HP musuh ≤ 0 maka battle selesai, turn musuh dilewati.
4. Event `onStand`, dan `onPerfect` jika Perfect.

### 2.5 Reshuffle
- Jika Draw Pile kosong saat HIT, Discard Pile dikocok menjadi Draw Pile baru.
- Jika Draw Pile dan Discard Pile sama-sama kosong (semua kartu ada di Table), HIT dinonaktifkan.
- Kartu di Table tidak ikut di-reshuffle.

---

## 3. Core Rules

### 3.1 Bust Limit dan Perfect
- `Bust Limit` default = **21**.
- **Perfect** = `Total Value` tepat **21** (angka 21 selalu tetap, tidak ikut berubah saat Bust Limit berubah).
- Konsekuensi: relic yang menaikkan Bust Limit memberi ruang aman, tapi Perfect tetap harus tepat 21.

### 3.2 Nilai Ace (soft total)
- Ace bernilai 11 selama total tidak melebihi Bust Limit. Jika melebihi, Ace dihitung 1.
- Dengan banyak Ace, sebanyak mungkin Ace dihitung 11 tanpa melewati Bust Limit.
- **Chips Ace = nilai yang sedang dihitung** (11 atau 1). Dihitung ulang setiap kali kartu baru ditarik.

### 3.3 Chips dasar kartu angka
Chips kartu angka standar = **Value kartu**. Jadi tanpa modifier, `Chips = Total Value`. Ini baseline yang dipakai semua kartu dan relic untuk dibandingkan.

### 3.4 Bust Chance (fitur UI wajib)
UI menampilkan persentase peluang bust pada HIT berikutnya, dihitung eksak dari isi Draw Pile saat ini:

```
BustChance = (jumlah kartu di Draw Pile yang akan membuat bust) / (jumlah kartu Draw Pile)
```
Jika Draw Pile kosong, hitung dari Discard Pile (akan di-reshuffle). Kartu yang sudah di-Peek ditampilkan sebagai 0% atau 100%.

### 3.5 Rule Clarifications (semua keputusan aturan ambigu)

| Pertanyaan | Keputusan |
|---|---|
| Bonus Perfect saat Extended Limit aktif? | Tetap di 21. Tapi Extended Limit menurunkan bonus Perfect jadi ×2 (lihat relic) |
| Safety Helmet membatalkan apa? | Bust dibatalkan: kartu penyebab bust dipindah ke Discard, Total kembali ke nilai sebelumnya, **turn tetap lanjut**. 1x per battle |
| Eraser: apa yang dihapus? | Kartu **tepat sebelum Eraser** di Table. Kartu itu pindah ke Discard Pile. Value, Chips, dan Mult-nya ikut hilang dari perhitungan. Eraser sendiri tetap di Table |
| Eraser dan Glass Card | Glass yang dihapus Eraser tidak di-roll hancur (karena tidak ada di Table saat Clean Up) |
| Eraser dan Golden Ticket | Golden Ticket yang dihapus tidak memberi Coins |
| Glass saat Bust | Tetap di-roll hancur 25% saat Clean Up |
| Ace saat relic mengubah limit | Dihitung ulang setiap kartu ditambah, selalu mengikuti Bust Limit saat ini |
| Block bertahan antar turn? | Tidak. Block hanya menyerap serangan di turn musuh berikutnya, lalu hilang |
| Debuff musuh (Squeeze) berlaku berapa lama? | Hanya 1 turn pemain berikutnya |
| Curse dari musuh permanen? | Tidak. Kartu Dud dari musuh hanya ada selama battle itu |
| Kartu Exhaust | Dikeluarkan dari battle sampai battle berikutnya (kembali ke dek di battle selanjutnya) |

---

## 4. Score Pipeline (SATU urutan resmi)

Semua perhitungan skor mengikuti urutan ini. Tidak boleh ada rumus lain di kode.

```
Tahap 1  BASE CHIPS     = jumlah Chips semua kartu di Table (termasuk upgrade kartu)
Tahap 2  BONUS CHIPS    = + bonus chips dari relic          -> Chips Total
Tahap 3  ADDITIVE MULT  = 1 + jumlah semua "+X Mult"        -> Mult Total
Tahap 4  MULTIPLICATIVE = × setiap "×X Mult" (Glass, Perfect, Underdog, dst.)

Damage = floor( Chips Total × Mult Total × (semua multiplikatif dikalikan) )
```

Aturan tambahan:
- "×3 saat Perfect" adalah multiplikatif di Tahap 4, bukan bonus terpisah.
- **Perfect dan Underdog tidak bisa aktif bersamaan** (Underdog hanya untuk Stand ≤ 15).
- Setiap hitungan menghasilkan **Score Log** berupa daftar baris (`"Pair Power: +15 chips"`), dipakai UI untuk menampilkan rincian dan dipakai simulator untuk debugging.

**Contoh hitungan.** Table: `7`, `Feather`, `7`, `3`. Relic: Lucky Seven, Pair Power.

| Tahap | Perhitungan | Hasil |
|---|---|---|
| Total Value | 7 + 2 + 7 + 3 | 19 (bukan Perfect) |
| Base Chips | 7 + 0 + 7 + 3 | 17 |
| Bonus Chips | Pair Power (+15) | 32 |
| Additive Mult | 1 + 1 (Feather) + 1 (Lucky Seven) | 3 |
| Multiplikatif | tidak ada | ×1 |
| **Damage** | 32 × 3 | **96** |
| Guard | floor(19 / 4) | 4 Block |

Kalau kartu terakhir adalah `5` (total 21, Perfect): 34 chips × 3 mult × 3 Perfect = **306** (jackpot).

**Target skala damage** (acuan tuning): turn biasa awal run 12–25, turn bagus pertengahan 40–100, jackpot build lengkap 150–300.

---

## 5. Card System (16 jenis kartu)

### 5.1 Dek Awal (12 kartu)
`2, 3, 4, 5, 5, 6, 7, 7, 8, 9, 10, Ace`

Duplikat 5 dan 7 sengaja ada agar Pair Power dan Lucky Seven punya peluang aktif sejak awal.

### 5.2 Prinsip Desain Kartu: Uji "Kapan Saya TIDAK Mau Kartu Ini?"
Setiap kartu spesial wajib punya jawaban konkret. Kartu yang tidak punya jawaban berarti kurang trade-off dan harus didesain ulang.

### 5.3 Daftar Kartu

**Kartu standar (10 jenis)**

| Kartu | Value | Chips | Mult |
|---|---|---|---|
| Angka 2 s/d 10 | = angka | = angka | - |
| Ace | 1 atau 11 (otomatis) | = value yang dihitung | - |

**Kartu spesial (6 jenis)**

| Kartu | Value | Chips | Mult | Efek | Kapan TIDAK dipilih |
|---|---|---|---|---|---|
| **Feather** | 2 | 0 | +1 Mult | **Exhaust**: hanya sekali per battle | Saat butuh chips; hanya membayar kalau total chips sudah ≥ 3 |
| **Heavy Iron** | 9 | 27 | - | - | Saat total sudah ≥ 13 (hampir pasti bust) |
| **Glass Card** | 4 | 12 | ×1.5 | 25% hancur permanen tiap turn ia ada di Table (termasuk saat Bust) | Saat dek kecil dan tiap kartu berharga |
| **Eraser** | 0 | 0 | - | Saat ditarik, hapus kartu sebelumnya di Table (lihat 3.5) | Saat kartu sebelumnya bagus; Eraser memakai 1 Hit tanpa menambah skor |
| **Golden Ticket** | 5 | 5 | - | +12 Coins jika Stand sukses dengan kartu ini di Table | Saat butuh skor, karena nilainya hanya setara angka 5 biasa |
| **Dud** (curse) | 3 | 0 | - | Tidak ada. Ditambahkan oleh musuh ke Draw Pile selama battle | Selalu buruk. Jebakan |

### 5.4 Upgrade Kartu
- Di Rest Site: kartu mendapat `+6 Chips` permanen (`chipBonus`).
- Maksimal 1 upgrade per kartu.
- Kartu yang di-upgrade ditandai ikon di UI.

### 5.5 Rarity dan Sumber
| Rarity | Kartu | Muncul di |
|---|---|---|
| Common | Heavy Iron, Golden Ticket | Reward, Shop |
| Uncommon | Feather, Eraser | Reward, Shop |
| Rare | Glass Card | Reward, Shop |

Reward Fight menawarkan **3 pilihan kartu** acak (boleh skip, dapat +10 Coins jika skip).

---

## 6. Relic System (8 relic, 6 masuk MVP)

| # | Relic | Efek | Catatan Balance | MVP |
|---|---|---|---|---|
| 1 | **Lucky Seven** | +1 Mult jika ada kartu bernilai 7 di Table saat Stand | Turun dari +15. Cocok dengan dek awal (dua 7) | Ya |
| 2 | **Pair Power** | +15 Bonus Chips jika ada minimal 2 kartu dengan **rank** sama di Table | Turun dari +50. Pair diukur dari rank (Ace dan Ace = pair, Dud tidak punya rank) | Ya |
| 3 | **Underdog Badge** | ×2.5 (multiplikatif) jika Stand pada Total Value ≤ 15 | Naik dari ×2 supaya bersaing: 15 chips × 2.5 = 37 aman vs mengejar 21 yang berisiko | Ya |
| 4 | **Safety Helmet** | 1x per battle, membatalkan Bust (lihat 3.5) | Kuat tapi terbatas | Ya |
| 5 | **Extended Limit** | Bust Limit jadi 23. **Bonus Perfect turun jadi ×2** | Trade-off eksplisit: aman vs jackpot | Tidak (Phase 2) |
| 6 | **Loaded Dice** | +2 Peek charge per battle. Setelah Peek, boleh memindahkan kartu itu ke dasar Draw Pile (1x per turn) | Didesain ulang dari "kartu pertama ≤ 4" yang menurunkan potensi damage | Ya |
| 7 | **VIP Pass** | Harga Shop -50% (relic, kartu, remove) | Ekonomi, butuh Shop matang | Tidak (Phase 2) |
| 8 | **Vampiric Chip** | Pulihkan 5 HP setiap Perfect | Sinergi dengan Extended Limit adalah risiko, uji di simulator | Ya |

**Relic awal:** di awal run pemain memilih 1 dari 3 relic acak (dari relic MVP) supaya build punya arah sejak lantai 1.

**Sumber relic:** pilihan awal, Shop, dan hadiah Boss (Phase 2: Elite).

---

## 7. Enemy System

### 7.1 Player
- **Max HP awal: 70.** Tidak ada regenerasi otomatis. Pemulihan lewat Rest Site (+30% Max HP) dan Vampiric Chip.

### 7.2 Jenis Intent
| Intent | Efek |
|---|---|
| **Attack X** | Damage X (dikurangi Block) |
| **Heavy Attack X** | Damage besar, ditampilkan merah |
| **Squeeze** | Bust Limit pemain -2 di turn pemain berikutnya (+ damage ringan) |
| **Curse** | Tambahkan 1 kartu Dud ke Draw Pile (battle ini saja) |

Intent selalu ditampilkan **sebelum** pemain mengambil keputusan, sehingga pemain bisa merencanakan (mis. memilih Stand aman sebelum Heavy Attack, atau mengejar jackpot sebelum Squeeze).

### 7.3 Daftar Musuh Act 1

| Musuh | HP | Pola Intent (berulang) | Peran |
|---|---|---|---|
| **Rookie Gambler** | 32 | Attack 5, Attack 7 | Tutorial, ancaman rendah |
| **Shill** | 38 | Attack 6, Curse | Mengotori dek, menguji manajemen risiko |
| **Loan Shark** | 44 | Attack 8, Squeeze | Mengajarkan Underdog dan Stand aman |
| **Croupier** | 50 | Attack 7, Attack 7, Heavy Attack 14 | Menguji Guard dan timing |
| **THE HOUSE (Boss)** | 180 | Fase 1 (HP > 50%): Attack 10, Squeeze. Fase 2 (HP ≤ 50%): Attack 14, Curse, Curse | Ujian akhir Act |

Pool untuk Fight: acak dari 4 musuh biasa (tanpa mengulang berturut-turut).

> Angka awal. Target: rata-rata 3–4 turn per Fight, pemain tipikal kehilangan 15–25 HP per Fight.

---

## 8. Progression, Map & Economy

### 8.1 Map
8 lantai, **linear dengan 2 pilihan node per lantai** (pemain memilih salah satu).

| Lantai | Pilihan |
|---|---|
| 1 | Fight (paksa) |
| 2 | Fight / Fight |
| 3 | Fight / Shop |
| 4 | Fight / Rest |
| 5 | Fight / Shop |
| 6 | Fight / Rest |
| 7 | Shop / Rest (paksa persiapan boss) |
| 8 | **Boss** |

### 8.2 Tipe Node
| Node | Isi |
|---|---|
| **Fight** | Melawan musuh biasa. Reward: Coins + pilih 1 dari 3 kartu |
| **Shop** | Beli kartu, relic, atau Remove Card (lihat 8.4) |
| **Rest** | Pilih satu: pulihkan 30% Max HP, atau Upgrade 1 kartu (+6 Chips) |
| **Boss** | Pertarungan akhir. Menang = Victory |

### 8.3 Coins
| Sumber | Jumlah |
|---|---|
| Fight | 15 - 25 |
| Boss | 50 |
| Skip reward kartu | +10 |
| Golden Ticket | +12 per Stand sukses |

### 8.4 Shop (harga awal)
| Item | Harga |
|---|---|
| Kartu Common | 35 - 45 |
| Kartu Uncommon | 55 - 70 |
| Kartu Rare | 80 - 95 |
| Relic | 90 - 140 |
| Remove Card | 50 (naik +25 tiap dipakai dalam satu run) |

Stok Shop: 3 kartu, 1 relic (2 jika tersedia), 1 slot Remove.

### 8.5 Kondisi Menang dan Kalah
- **Victory:** mengalahkan THE HOUSE.
- **Game Over:** HP Player ≤ 0. Run berakhir, layar ringkasan (lantai tercapai, relic, dek, seed).
- Tidak ada meta-progression di MVP.

---

## 9. Technical Architecture

### 9.1 Prinsip
1. **Core logic bebas `love.*`.** Folder `core/` hanya Lua murni sehingga bisa dijalankan tanpa jendela (untuk simulator dan unit test).
2. **Data-driven.** Kartu, relic, dan musuh didefinisikan sebagai tabel di `data/`, bukan fungsi hardcode.
3. **Definisi vs Instance.** Definisi kartu (statis) dipisah dari instance kartu (state per kartu di dek pemain).
4. **RNG ber-seed.** Semua acak lewat satu `RNG` dengan seed run, sehingga bug dan hasil simulasi bisa direproduksi.
5. **Satu Score Pipeline.** Hanya ada satu fungsi `Scoring.compute(table, relics, ctx)`.

### 9.2 Struktur Folder
```
risk-reckon/
├── main.lua              -- bootstrap + state machine
├── conf.lua              -- window 1280x720
├── core/                 -- Lua murni, tanpa love.*
│   ├── rng.lua
│   ├── deck.lua          -- draw/discard/reshuffle
│   ├── battle.lua        -- aturan battle (hit/peek/stand/bust)
│   ├── scoring.lua       -- Score Pipeline + Score Log
│   ├── events.lua        -- event bus (hook relic & kartu)
│   ├── relic_manager.lua
│   ├── enemy_ai.lua
│   └── run.lua           -- state run: dek, relic, HP, coins, map
├── data/
│   ├── cards.lua
│   ├── relics.lua
│   ├── enemies.lua
│   └── map.lua
├── states/               -- layar (pakai love.*)
│   ├── menu.lua  map.lua  battle_view.lua  shop.lua
│   ├── rest.lua  reward.lua  game_over.lua  victory.lua
├── ui/                   -- widget: button, tooltip, bar, card_view, float_text
├── lib/                  -- push.lua, flux.lua
├── assets/               -- sprites, sfx, fonts
└── tools/
    └── sim.lua           -- simulator balancing headless
```

### 9.3 Definisi vs Instance Kartu
```lua
-- data/cards.lua  (statis)
return {
  heavy_iron = {
    name = "Heavy Iron", rank = "H", value = 9, chips = 27,
    rarity = "common", tags = {},
  },
  glass = {
    name = "Glass Card", rank = "G", value = 4, chips = 12,
    mulMult = 1.5, shatterChance = 0.25, rarity = "rare",
  },
  feather = {
    name = "Feather", rank = "F", value = 2, chips = 0,
    addMult = 1, exhaust = true, rarity = "uncommon",
  },
  eraser = {
    name = "Eraser", rank = nil, value = 0, chips = 0,
    onDraw = "erase_previous", rarity = "uncommon",
  },
}

-- core/deck.lua  (instance, state per kartu)
function Deck.newCard(defId)
  return { uid = nextUid(), def = defId, chipBonus = 0, upgraded = false }
end
```
Upgrade (`chipBonus`) dan kartu Glass yang hancur (instance dihapus dari dek) menjadi sederhana karena state ada di instance.

### 9.4 Event Hooks
Daftar event yang bisa didengarkan relic dan kartu:

`onBattleStart`, `onTurnStart`, `onPeek`, `onDraw`, `onBust` (bisa dibatalkan), `onBeforeScore` (mengumpulkan modifier), `onStand`, `onPerfect`, `onEnemyTurn`, `onCardShatter`, `onBattleEnd`, `onShopOpen`.

```lua
-- data/relics.lua (contoh data-driven)
return {
  lucky_seven = {
    name = "Lucky Seven",
    onBeforeScore = function(ctx)
      if ctx:tableHasValue(7) then ctx:addMult(1, "Lucky Seven") end
    end,
  },
  safety_helmet = {
    name = "Safety Helmet",
    onBust = function(ctx)
      if not ctx.battle.flags.helmetUsed then
        ctx.battle.flags.helmetUsed = true
        ctx:cancelBust()
      end
    end,
  },
}
```

### 9.5 Simulator Balancing Headless (`tools/sim.lua`)
Dijalankan dengan LuaJIT/Lua biasa (atau `love . --sim`), tanpa grafis. Memakai `core/` yang sama dengan game.

**Bot policy yang diuji:**
| Bot | Strategi |
|---|---|
| `cautious` | Stand di Total ≥ 15 |
| `standard` | Stand di Total ≥ 17 |
| `greedy` | Stand di Total ≥ 19 |
| `adaptive` | Hit jika Bust Chance < ambang yang bergantung HP musuh/Intent |

**Metrik yang diukur** (minimal 10.000 battle per konfigurasi):
- Bust rate per turn per bot
- Distribusi damage per turn (rata-rata, median, persentil 95)
- Rata-rata turn per Fight, HP hilang per Fight
- Win rate Act 1 per bot (dengan dek dan relic acak)
- Damage rata-rata per relic dibanding tanpa relic (**relic yang menyimpang jauh = rusak**)
- Frekuensi Perfect

**Target awal (acuan, bukan harga mati):**
| Metrik | Target |
|---|---|
| Bust rate bot `standard` | 20 - 30% per turn |
| Turn per Fight | 3 - 4 |
| Win rate Act 1 bot `standard` | 40 - 60% |
| Selisih win rate `cautious` vs `greedy` | < 15 poin (tidak ada strategi dominan) |
| Tiap relic | Menaikkan damage rata-rata 10 - 40% (bukan 300%) |

### 9.6 State Machine (`main.lua`)
`MENU` → `RELIC_PICK` → `MAP` → (`BATTLE` | `SHOP` | `REST`) → `REWARD` → `MAP` ... → `VICTORY` / `GAME_OVER`

Setiap state punya `enter()`, `update(dt)`, `draw()`, `keypressed()`, `mousepressed()`.

### 9.7 Library
| Library | Fungsi | Status |
|---|---|---|
| `push.lua` | Resolusi tetap 1280×720 dan scaling | Dipakai |
| `flux` | Tween animasi (scale, fade, posisi) | Dipakai |
| `bump` | Collision | **Dibuang** (tidak relevan di game kartu) |

---

## 10. UI/UX & Art Direction

### 10.1 Visual Style
- **Theme:** Retro Arcade Card Table / Dark Fantasy Casino.
- **Resolusi:** 1280×720 fixed via `push.lua`. Resolusi virtual tetap 1280x720; ukuran window dipilih pemain lewat Settings; tidak ada layout fluid.
- **Prinsip aset:** mulai dari **placeholder (kotak + teks)**. Sprite dan SFX final baru dipasang setelah mekanik terbukti seru (Milestone 3).

### 10.2 Layout
| Area | Isi |
|---|---|
| **Top** | Progress map, HP Player, HP + Intent musuh (ikon + angka, jelas) |
| **Center** | Table (kartu yang ditarik), **Score Panel**: `Chips × Mult`, dan angka Total Value / Bust Limit |
| **Left** | Daftar Relic (ikon, tooltip saat hover) |
| **Right** | Panel **Bust Chance** (persen besar, berwarna: hijau/kuning/merah) dan sisa Peek charge |
| **Bottom** | Draw Pile (kiri, jumlah kartu), tombol **HIT / PEEK / STAND** (tengah), Discard Pile (kanan) |

### 10.3 UI Wajib (jangan dipotong)
1. **Bust Chance** selalu terlihat.
2. **Score Breakdown** (dari Score Log) tampil saat Stand, baris demi baris, supaya pemain paham dari mana damage berasal.
3. **Tooltip** untuk setiap kartu, relic, dan Intent.
4. **Preview Damage** sementara (damage jika Stand sekarang) terlihat di Score Panel.
5. Konfirmasi visual saat Guard (Block) didapat.

### 10.4 Game Feel (setelah core terbukti)
- **Floating text** angka Chips dan Mult dengan animasi scale saat kartu ditarik.
- **SFX:** draw card, pitch naik saat total naik, ledakan saat Bust, suara hit musuh.
- **Screen Shake:** ringan saat damage besar dan saat Bust.
- Sumber aset: buat SFX sendiri (generator seperti jsfxr/bfxr), atau pakai aset berlisensi bebas seperti paket CC0 dari Kenney. Catat sumber dan lisensi setiap aset di `assets/CREDITS.md`.

---

## 11. Implementation Roadmap (21 Hari, 4 Milestone)

### Milestone 1 (Hari 1 - 5): Core Logic + Simulator
| Hari | Target |
|---|---|
| 1 | Setup project, `conf.lua`, struktur folder, `rng`, `deck`, definisi kartu data-driven |
| 2 | `battle.lua`: Hit, Peek, Stand, Bust, Reshuffle, soft Ace |
| 3 | `scoring.lua` (Score Pipeline + Score Log), Guard, Bust Chance |
| 4 | Event bus + 6 relic MVP + 6 kartu spesial + AI musuh dan Intent |
| 5 | **`tools/sim.lua`**: bot, metrik, laporan awal. Tuning putaran pertama |

**Gate M1:** simulator berjalan, tidak ada relic/kartu yang jelas rusak. Jika tidak, perbaiki desain **sebelum** lanjut.

### Milestone 2 (Hari 6 - 8): Text Prototype
| Hari | Target |
|---|---|
| 6 | Battle playable dengan UI teks/kotak sederhana (tanpa sprite) |
| 7 | State machine + Run state (dek, relic, HP, coins) + Relic Pick |
| 8 | **Playtest pribadi 10 battle**, catat apakah keputusan hit/stand terasa menarik |

**Gate M2 (kill criteria):** jika satu battle terasa membosankan atau keputusan terasa terlalu jelas, **ubah desain** (tambah/ubah resource keputusan) sebelum membangun UI.

### Milestone 3 (Hari 9 - 15): Full Run dengan Placeholder UI
| Hari | Target |
|---|---|
| 9 - 10 | Map Screen (8 lantai, 2 pilihan) + navigasi state |
| 11 | Reward Screen (3 kartu, skip) + Coins |
| 12 | Shop Screen (beli, Remove Card) |
| 13 | Rest Screen (heal / upgrade kartu) |
| 14 | Boss, Victory/Game Over screen, ringkasan run |
| 15 | Layout UI final (Bust Chance, Score Breakdown, tooltip), **satu run penuh bisa diselesaikan** |

**Gate M3:** 1 run penuh dari menu sampai Victory/Game Over tanpa crash.

### Milestone 4 (Hari 16 - 21): Polish & Release
| Hari | Target |
|---|---|
| 16 - 17 | Sprite kartu dasar, ikon relic, font, tema visual |
| 18 | Floating text, tween, Screen Shake |
| 19 | Audio SFX dan musik sederhana |
| 20 | Balancing akhir lewat simulator + playtest, perbaikan bug |
| 21 | Build `.love` dan `.exe` standalone, README, CREDITS |

### Daftar Potongan (jika terlambat, buang dari atas ke bawah)
1. Musik (cukup SFX)
2. Screen Shake dan floating text
3. Sprite kartu (tetap pakai kotak + teks yang rapi)
4. Relic ke-6 (Loaded Dice) dan Vampiric Chip
5. Kartu Glass dan Eraser

> Versi 14 hari hanya realistis jika memakai potongan 1 sampai 4 sekaligus.

### Risk Register
| Risiko | Dampak | Mitigasi |
|---|---|---|
| Loop hit/stand tidak seru | Kritis | Gate M2 dan simulator sejak Hari 5 |
| Scope UI membengkak | Tinggi | Placeholder dulu, daftar potongan |
| Balance rusak karena kombinasi relic | Sedang | Simulator + Score Log |
| Aset audio/visual tidak ada | Sedang | Generator SFX, aset CC0, dicatat di CREDITS |

---

## 12. Backlog (Di Luar MVP)

- Node **Elite** (reward relic) dan node **Event**
- Act 2 dan 3, lebih banyak musuh dan boss
- Relic Extended Limit dan VIP Pass, relic dan kartu tambahan
- Hand bonus ala poker (pair, straight) sebagai lapisan skor tambahan
- Meta-progression, unlock kartu/relic, tingkat kesulitan (Ascension)
- Save/Load run di tengah jalan
- Pengaturan audio dan opsi aksesibilitas (colorblind)

---

## 13. Definition of Done (MVP)

- [ ] Satu run penuh (8 lantai) bisa dimainkan dari menu sampai Victory/Game Over
- [ ] Semua aturan di bagian 2, 3, dan 4 terimplementasi sesuai dokumen
- [ ] 16 jenis kartu, 6 relic, 5 musuh (4 biasa + 1 boss) berfungsi
- [ ] Simulator berjalan dan menghasilkan laporan metrik
- [ ] Bust Chance, Score Breakdown, dan tooltip tampil di UI
- [ ] Build standalone `.love` dan `.exe`
- [ ] `assets/CREDITS.md` lengkap

---
*GDD Version 1.1 - Risk & Reckon*
