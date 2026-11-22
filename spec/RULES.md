# RULES.md — Aturan Normatif Risk & Reckon v1.1

Kata kunci: **MUST** = wajib, **SHOULD** = disarankan. Setiap aturan punya ID untuk dirujuk di test dan commit.

## A. Istilah
- **Table**: kartu yang ditarik pemain di turn ini. **Draw Pile / Discard Pile**: tumpukan dek.
- **Total Value**: nilai hitung (soft) semua kartu di Table. **Bust Limit**: batas default 21.
- **Perfect**: Total Value tepat sama dengan `battle.perfectValue` (21).
- **Guard/Block**: penyerap damage musuh di turn musuh berikutnya.
- **Intent**: aksi musuh yang ditampilkan sebelum pemain bertindak.

## B. Battle Flow
- **R-001** Awal battle: semua kartu dek (instance) MUST dikembalikan ke Draw Pile dan dikocok dengan RNG ber-seed; Table dan Discard kosong.
- **R-002** Awal battle: Peek charges = `battle.peekCharges` (+ bonus relic). Musuh MUST menampilkan Intent pertama.
- **R-003** Awal turn pemain: `Total Value=0`, `Chips=0`, `Mult=1`, `Block=0`; memicu `onTurnStart`; debuff Squeeze musuh diterapkan.
- **R-004** `hit`: ambil kartu teratas Draw Pile ke Table, picu `onDraw`, hitung ulang Total Value. Jika Total Value > Bust Limit → bust (R-010).
- **R-005** `hit` MUST dinonaktifkan jika Table sudah `battle.tableMax` kartu, atau Draw dan Discard Pile kosong.
- **R-006** Jika Draw Pile kosong saat `hit` dan Discard tidak kosong: Discard dikocok menjadi Draw Pile. Kartu di Table MUST NOT ikut.
- **R-007** `peek`: tampilkan kartu teratas tanpa menariknya; menghabiskan 1 Peek charge; MUST ditolak jika charge = 0 atau Draw Pile kosong.
- **R-008** `stand`: MUST ditolak jika Table kosong (`mustHaveCardToStand`).
- **R-009** `stand`: jalankan `Scoring.compute` → damage; `Block = floor(TotalValue / battle.guardDivisor)`; kurangi HP musuh; picu `onStand` (dan `onPerfect` jika Perfect). Jika HP musuh ≤ 0 → battle menang, turn musuh dilewati.
- **R-010** Bust: damage 0, Block 0, tidak ada koin Golden Ticket; turn pemain berakhir; turn musuh tetap berjalan. `onBust` dipicu SEBELUM bust diselesaikan dan bisa dibatalkan.
- **R-011** Turn musuh: jalankan Intent yang sedang ditampilkan; damage dikurangi Block dulu; lalu pilih dan tampilkan Intent berikutnya.
- **R-012** Clean Up (urutan): (1) roll Glass Card yang masih di Table; (2) kartu Table → Discard, kecuali kartu `exhaust` yang keluar dari battle; (3) turn pemain berikutnya.
- **R-013** Kartu `exhaust` kembali ke dek di battle berikutnya (tidak dihapus permanen).

## C. Skor — Score Pipeline (satu-satunya rumus)
- **R-020** Urutan MUST persis:
  1. `BaseChips` = jumlah chips semua kartu Table (+ `chipBonus` instance).
  2. `BonusChips` = tambahan chips dari relic → `ChipsTotal`.
  3. `MultTotal` = `1 + Σ addMult` (kartu dan relic).
  4. `MulFactor` = hasil kali semua `mulMult` (kartu, relic, Perfect).
  5. `Damage = floor(ChipsTotal × MultTotal × MulFactor + 1e-9)` (epsilon wajib agar hasil float konsisten).
- **R-021** Perfect memberi `MulFactor × battle.perfectMult` (3; menjadi 2 jika Extended Limit aktif). Ini multiplikatif, bukan bonus terpisah.
- **R-022** Underdog (×2.5 jika Total Value ≤ 15) dan Perfect MUST NOT aktif bersamaan.
- **R-023** Setiap perhitungan MUST menghasilkan `ScoreLog`: daftar baris `{source, kind, amount}` (mis. `{"Pair Power","chips",15}`) untuk UI dan debugging.
- **R-025 Closeness Ramp**: pada `stand` yang BUKAN Perfect dan BUKAN Underdog, `MulFactor` dikalikan faktor `config.closenessRamp[TotalValue]` (default: 18→×1.4, 19→×1.8, 20→×2.4; selain itu ×1). Ini multiplikatif di Tahap 4. Ramp tidak berlaku saat bust.
- **R-026** Ramp, Perfect, dan Underdog saling eksklusif (maksimal satu aktif). Total 22 atau 23 (Extended Limit) = ×1.
- **R-024** Perfect hanya bisa tercapai jika Bust Limit saat ini ≥ 21 (Squeeze −2 membuat Perfect mustahil di turn itu).

## D. Ace dan Total Value
- **R-030** Hitung Ace sebagai 1; lalu naikkan sebanyak mungkin Ace menjadi 11 selama total ≤ Bust Limit saat ini. Dihitung ulang setiap kartu ditambah.
- **R-031** Chips Ace = nilai yang sedang dihitung (11 atau 1).
- **R-032** Kartu angka standar: chips = value. Tanpa modifier, `Chips = Total Value`.

## E. Bust Chance (UI wajib)
- **R-040** `BustChance = (#kartu di Draw Pile yang membuat bust jika ditarik) / (#kartu Draw Pile)`. Ace dinilai 1 jika 11 akan bust. Jika Draw Pile kosong, hitung dari Discard Pile. Kartu yang sudah di-Peek = 0 atau 1.

## F. Kartu spesial
- **R-050 Feather**: `exhaust`. **R-051 Glass**: 25% hancur permanen (instance dihapus dari dek) saat Clean Up jika ada di Table, termasuk saat Bust.
- **R-052 Eraser**: saat ditarik, pindahkan kartu tepat sebelumnya di Table ke Discard (value/chips/mult-nya hilang dari perhitungan). Eraser tetap di Table. Jika Table hanya berisi Eraser, tidak ada efek. Glass yang dihapus tidak di-roll; Golden Ticket yang dihapus tidak memberi koin.
- **R-053 Golden Ticket**: +12 koin jika `stand` sukses dengan kartu ini masih di Table.
- **R-054 Dud**: curse, hanya ada selama battle, tidak punya rank (tidak bisa membentuk pair).
- **R-055 Upgrade** (Rest): `chipBonus += 6`, maksimal 1 per kartu.

## G. Relic
- **R-060** Relic didefinisikan deklaratif di `data/relics.json` dan diproses event bus. Relic `mvp:false` MUST NOT muncul di pool MVP.
- **R-061 Safety Helmet**: 1x per battle membatalkan bust: kartu penyebab → Discard, Total kembali ke nilai sebelumnya, **turn berlanjut**.
- **R-062 Extended Limit**: Bust Limit 23, Perfect tetap di 21, bonus Perfect ×2.
- **R-063 Pair Power**: pair dihitung dari `rank` sama; kartu dengan `rank=null` diabaikan.
- **R-064 Lucky Seven**: berlaku jika ada kartu dengan counted value 7 (Ace tidak dihitung 7).
- **R-065 Loaded Dice**: +2 Peek charge per battle; setelah Peek boleh kirim kartu itu ke dasar Draw Pile, 1x per turn.

## H. Musuh
- **R-070** Pola Intent berulang (loop). Intent ditampilkan sebelum pemain bertindak.
- **R-071** `squeeze`: Bust Limit pemain −`bustLimitReduction` hanya di turn pemain berikutnya, plus `damage` ringan.
- **R-072** `curse`: tambahkan `count` kartu Dud ke Draw Pile (battle ini saja) lalu kocok.
- **R-073** Boss berganti fase berdasarkan HP (`hp_pct_above_50` / `hp_pct_at_or_below_50`); fase dievaluasi saat memilih Intent berikutnya dan indeks pola di-reset saat fase berubah.

- **R-074 Enemy Scale**: saat battle dimulai, HP musuh = `floor(hp × enemyScale.hp)` dan semua `damage` Intent = `floor(damage × enemyScale.damage)` (nilai dari `config.enemyScale`, default 1.3). Ini tuas kesulitan global.

## I. Run, Map, Ekonomi
- **R-080** Run dimulai: pemain memilih 1 dari 3 relic acak (pool MVP). Dek awal dari `config.startingDeck`. Seed run ditampilkan.
- **R-081 (v1.3)** Peta bercabang ala Slay the Spire. Grid lebar 5 lajur, 8 lantai (lantai 1 = Fight semua; lantai 8 = satu node Boss; lantai 7 = semua Rest). Mulai 3 jalur dari lantai 1. Tiap node terhubung ke 1-2 node di lantai berikutnya pada lajur yang sama atau bersebelahan; garis tidak boleh bersilangan. Peta dibangun dari seed run (deterministik). Bobot tipe node (lantai 2-6): Fight 50%, Elite 15%, Shop 15%, Rest 20%. Elite tidak muncul di lantai < 3. Tidak ada dua Elite, Shop, atau Rest berurutan di satu jalur. Setiap jalur ke Boss melewati minimal 3 Fight. Setiap peta punya minimal 1 Shop dan 1 Rest yang dapat dijangkau.
- **R-082** Reward Fight: koin sesuai `config.rewards` + 3 pilihan kartu (`rewardable:true`); skip = +10 koin.
- **R-083** Rest: pilih satu — heal 30% Max HP, atau upgrade 1 kartu.
- **R-084** Shop: 3 kartu, 1 relic, 1 slot Remove Card (harga 50, +25 tiap pemakaian dalam run).
- **R-085** Victory = mengalahkan THE HOUSE. Game Over = HP ≤ 0. Tidak ada meta-progression.
- **R-086 Elite**: node baru. Dua musuh Elite di `data/enemies.json` (pool "elite"), HP sekitar 1.5x musuh biasa, satu mekanik khusus tiap Elite (gunakan Intent yang sudah ada). Hadiah: koin 30-45 + pilih 1 dari 3 relic (pool MVP, belum dimiliki).
