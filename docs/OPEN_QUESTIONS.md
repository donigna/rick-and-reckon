# Open Questions & Design Decisions

Catatan keputusan ambigu / perbedaan antara GDD v1.1, RULES.md, dan implementasi.

---

## Deviasi yang Diketahui (saat ini)

### 1. Loaded Dice — satu kartu di Draw Pile
- **Situasi**: Jika Draw Pile hanya punya 1 kartu dan pemain sendToBottom, kartu tetap di posisi 1.
- **Keputusan**: Perilaku ini sesuai; "kirim ke bawah" berarti kartu berada di urutan terendah, namun jika hanya ada 1 kartu, urutannya tidak berubah.
- **Ref**: Tidak ada rule eksplisit di RULES.md.

### 2. Vampiric Chip — sustain exploit
- **Situasi**: Heal 5 HP setiap Perfect bisa dieksploitasi di pertempuran panjang.
- **Keputusan**: Ikuti RULES.md R-009 dan data/relics.json (heal 5 HP). Balancing melalui simulator, bukan hotfix.
- **Ref**: RULES.md R-009.

### 3. Underdog Badge vs Perfect — mutual exclusion
- **Situasi**: Jika Stand dengan nilai 21 (Perfect) dan total <= 15 (mustahil dengan nilai >= 21), namun ambiguitas tetap ada di RULES.md.
- **Keputusan**: Perfect mengalahkan Underdog. Jika `perfect = true`, Underdog tidak aktif.
- **Ref**: RULES.md R-022 "Underdog dan Perfect MUST NOT aktif bersama".
- **Kode**: `core/scoring.lua` — blok `if perfect then ... elseif underdogActive`.

### 4. Extended Limit (mvp: false) — tidak di pool MVP
- **Situasi**: Relic ini muncul di data/relics.json tapi `mvp: false`.
- **Keputusan**: Dikecualikan dari pool awal dan elite reward. Hanya tersedia di Phase 2.
- **Status**: Diimplementasi, dikonfirmasi oleh T05.

### 5. Shop Remove Card — removeCount per run vs per shop visit
- **Situasi**: GDD tidak menyebutkan apakah removeCount di-reset saat masuk shop lagi atau hanya saat run baru.
- **Keputusan**: removeCount hanya di-reset saat run baru (core/run.lua). Harga naik permanen per run.
- **Ref**: Tidak ada rule eksplisit. Ikuti prinsip paling konservatif (harga terus naik).
- **Kode**: `core/run.lua:getRemoveCost()`.

### 6. Kartu Dud dari Curse — tidak masuk allCards
- **Situasi**: RULES.md R-081 menyebut Dud sebagai "kartu sementara" dari Curse enemy.
- **Keputusan**: Dud ditambahkan ke drawPile saja via `deck:addTemporaryToDraw()`, bukan allCards. Setelah battle, `run.deck = battle.deck.allCards` sehingga Dud otomatis hilang.
- **Ref**: RULES.md R-012, R-083.
- **Kode**: `core/battle.lua:executeEnemyTurn()`, `core/run.lua:applyBattleResult()`.

### 7. Glass Card — shatterChance dari data, bukan hardcode
- **Situasi**: Implementasi lama hardcode `< 0.25`. Sekarang dibaca dari `card.def.shatterChance`.
- **Status**: Di-refaktor. Nilai `shatterChance: 0.25` ada di data/cards.json.
- **Ref**: RULES.md R-013.

### 8. Golden Ticket — onStandCoins dari data, bukan hardcode
- **Situasi**: Implementasi lama hardcode `+ 12`. Sekarang dibaca dari `card.def.onStandCoins`.
- **Status**: Di-refaktor. Nilai `onStandCoins: 12` ada di data/cards.json.
- **Ref**: RULES.md R-053.

### 9. Enemy Scale (R-074) — HP dan damage dikali di awal battle
- **Situasi**: `enemyScale` di config mempengaruhi semua musuh, namun skala diterapkan saat EnemyAI dibuat, bukan saat battle dimulai.
- **Keputusan**: Scale diterapkan sekali di `EnemyAI:applyScale()` yang dipanggil dari `Battle.new()`.
- **Status**: Diimplementasi. Tidak ada test golden untuk nilai numerik karena bergantung pada config.

### 10. Rest site floor 7 — semua node Rest
- **Situasi**: RULES.md R-081 (v1.3) menyebut "lantai 7 = semua Rest". MapGen mengimplementasikan ini.
- **Status**: Diimplementasi dan dikonfirmasi oleh T08 (map layout test).
- **Ref**: RULES.md R-081 (v1.3).

### 11. Relic effect amount — driven by JSON (tidak hardcode)
- **Situasi**: Implementasi lama hardcode nilai efek relic (heal 5, addMult 1, chips 15, mulMult 2.5, bustiLimit 23, perfectMult 2).
- **Keputusan**: Semua nilai dibaca dari `data/relicsById[id].effect.*`.
- **Status**: Di-refaktor. Dikonfirmasi oleh tests/data_driven_test.lua.

### 12. Boss victory — tidak melalui reward state
- **Situasi**: Ketika Boss dikalahkan, `battle_view.lua` langsung ke state `victory`, bukan melalui `reward`.
- **Keputusan**: Ikuti GDD — kemenangan boss langsung menuju Victory screen. Coin boss tetap diberikan melalui `reward.lua:enter()` jika dipanggil.
- **Status**: Perlu validasi apakah Boss run perlu memberikan coin reward. -- TODO(spec)

### 13. Simulator win rate vs target
- **Situasi**: Standard bot run win rate ~21% (bawah target 25-45%). Greedy bot sangat rendah 8%.
- **Keputusan**: TIDAK mengubah balance. Hanya melaporkan. Angka target di simTargets bisa direvisi lewat diskusi dengan game designer setelah Gate M1.
- **Ref**: `data/config.json simTargets`, output `tools/sim.lua`.

---

## TODO(spec) — Butuh Jawaban

| ID | Pertanyaan | Pilihan sementara |
|----|-----------|-------------------|
| OQ-01 | Boss reward coin diberi atau tidak? | Ya, via reward.lua (coin boss = 50) |
| OQ-02 | Jika player punya 0 kartu di deck saat battle, apakah game over langsung? | Belum ada rule; engine berjalan normal (deck kosong = tidak bisa draw) |
| OQ-03 | Dapatkah pemain mempunyai > 1 relic dari pool yang sama? | Ya, karena pool tidak di-deduplicate saat shop membeli relic |
| OQ-04 | Perfect + Closeness Ramp — apakah ramp tetap diberikan jika Stand = 21? | Tidak — perfect path mengabaikan ramp (scoring.lua) |
