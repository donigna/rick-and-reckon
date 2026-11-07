# Changelog v1.1 -> v1.2 (hasil diagnosis simulator)

## Temuan
- Reward linear (chips = value) vs risiko bust eksponensial: EDPT datar di T=15..17 sementara bust 8% -> 23%, jadi bot hati-hati selalu menang.
- Guard (Block) terbukti kuat (mematikan Guard menurunkan win rate standard 92.9% -> 69.1%), dipertahankan sebagai tuas kesulitan.
- Kriteria Gate lama salah: "puncak EDPT di 16-19 dan EDPT(15) <= 90% puncak" tidak konsisten, dan "gap cautious vs greedy <= 15" hanya bisa dicapai dengan membuat semua bot kalah.

## Perubahan
1. **Closeness Ramp** (R-025): 18 x1.4, 19 x1.8, 20 x2.4 (Perfect 21 tetap x3). Perfect tetap x3 (R3 yang x4 ditolak karena mengubah aturan inti).
2. **Enemy Scale** (R-074): HP dan damage musuh x1.3 sebagai tuas kesulitan global.
3. **Gate M1 baru** (`config.simTargets`): kriteria berbasis konteks dan plateau EDPT, bukan puncak tunggal.
4. Golden test diperbarui; oracle Python diperbarui; kasus baru: ramp_20, no_ramp_at_17, underdog tanpa ramp.

## Catatan
Angka ramp dan scale adalah estimasi analitik yang cocok dengan data S2 (selisih ~2 poin). Tuning akhir dilakukan lewat playtest manusia di Milestone 2.
