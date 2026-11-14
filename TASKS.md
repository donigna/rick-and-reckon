# TASKS.md — Urutan Pengerjaan (3 minggu)

Format: `ID | Tugas | Acceptance Criteria`. Kerjakan berurutan. Jangan mulai milestone berikutnya sebelum Gate lolos.

## Milestone 1 — Core Logic + Simulator (Hari 1–5)
- **T01** | Setup project: `conf.lua`, struktur folder, `lib/json.lua`, loader `data/*.json`, `core/rng.lua` ber-seed | `luajit tests/run.lua` jalan; RNG dengan seed sama menghasilkan urutan sama.
- **T02** | `core/deck.lua`: instance kartu, kocok, draw, discard, reshuffle (R-001, R-005, R-006) | Test: reshuffle tidak menyertakan Table; draw dari pile kosong ditangani.
- **T03** | Soft total Ace + `core/scoring.lua` (R-020..R-032) | **Semua `cases` di `tests/scoring_cases.json` lulus**; `reference_scoring.py` tetap hijau.
- **T04** | `core/battle.lua`: hit, peek, stand, bust, Guard, Clean Up (R-003..R-013) + Bust Chance (R-040) | `bustChanceCases` dan `battleFlowCases` lulus.
- **T05** | `core/events.lua` + `relic_manager.lua` + 6 relic MVP (declaratif dari JSON) | Setiap relic punya test; Safety Helmet lulus `safety_helmet_cancels_bust`.
- **T06** | 6 kartu spesial (R-050..R-055) | Test Eraser, Glass (termasuk saat Bust), Golden Ticket, Feather exhaust.
- **T07** | `core/enemy_ai.lua`: Intent, pola loop, fase boss, squeeze, curse (R-070..R-073) | Test pola dan pergantian fase boss.
- **T08** | `tools/sim.lua`: bot `cautious`/`standard`/`greedy`/`adaptive`, metrik (bust rate, damage, turn/fight, win rate, damage per relic) | Laporan ditulis untuk ≥10.000 battle; membandingkan dengan `config.simTargets`.
- **GATE M1** | Tidak ada relic/kartu dominan atau mati (lihat `simTargets`). Jika gagal: tuning `data/*.json` atau ajukan perubahan desain di `docs/OPEN_QUESTIONS.md`. **Jangan lanjut ke UI.**

## Milestone 2 — Text Prototype (Hari 6–8)
- **T09** | `states/battle_view.lua` dengan UI kotak + teks (Table, Total, Bust Chance, tombol HIT/PEEK/STAND, Intent, HP) | Satu battle bisa dimainkan dengan mouse/keyboard.
- **T10** | State machine `main.lua` + `core/run.lua` (dek, relic, HP, koin) + `relic_pick` | Alur Menu → Relic Pick → Battle → kembali.
- **GATE M2** | Playtest 10 battle; catat apakah keputusan hit/stand menarik. Jika terasa datar, ubah desain dulu (jangan bangun UI).

## Milestone 3 — Full Run (Hari 9–15)
- **T11** | Map screen dari `data/map.json` | Memilih node per lantai berjalan.
- **T12** | Reward screen (3 kartu, skip, koin) | R-082.
- **T13** | Shop screen (beli, Remove Card) | R-084; harga naik sesuai aturan.
- **T14** | Rest screen (heal / upgrade) | R-083.
- **T15** | Boss, Victory, Game Over + ringkasan run (lantai, relic, dek, seed) | R-085.
- **T16** | UI final: Bust Chance, Score Breakdown dari `ScoreLog`, tooltip, Preview Damage | Semua elemen "UI Wajib" tampil.
- **T16b** | Settings: preset resolusi window (1280x720, 1600x900, 1920x1080, 2560x1440), toggle fullscreen (desktop/borderless), F11 global, simpan/muat settings.json dengan fallback aman, mouse koordinat push:toGame, letterbox border gelap | Menu settings berfungsi, tersimpan, letterbox konsisten.
- **GATE M3** | 1 run penuh dari menu sampai Victory/Game Over tanpa crash.

## Milestone 4 — Polish & Release (Hari 16–21)
- **T17** | Sprite kartu dasar, ikon relic, font; `assets/CREDITS.md` | Semua aset tercatat sumber dan lisensinya.
- **T18** | Floating text, tween (`flux`), Screen Shake | Aktif di draw, stand, bust.
- **T19** | SFX dan musik sederhana | Draw, bust, attack, pitch-up.
- **T20** | Balancing akhir (simulator + playtest), perbaikan bug | `simTargets` terpenuhi atau selisih dijelaskan.
- **T21** | Build `.love` dan `.exe`, README | Build berjalan di mesin bersih.

### Daftar potongan jika terlambat (buang dari atas)
1. Musik 2. Screen Shake dan floating text 3. Sprite (pakai kotak+teks rapi) 4. Loaded Dice dan Vampiric Chip 5. Kartu Glass dan Eraser

## Definition of Done (MVP)
- [ ] 1 run penuh 8 lantai, menu → Victory/Game Over, tanpa crash
- [ ] Semua `R-xxx` terimplementasi; `luajit tests/run.lua` hijau
- [ ] 16 jenis kartu, 6 relic MVP, 5 musuh berfungsi dari `data/*.json`
- [ ] Simulator menghasilkan laporan metrik
- [ ] Bust Chance, Score Breakdown, tooltip tampil
- [ ] Build `.love` dan `.exe`; `assets/CREDITS.md` lengkap
