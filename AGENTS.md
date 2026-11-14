# AGENTS.md — Risk & Reckon

Instruksi untuk AI coding agent (Claude Code, Codex, Cursor, dll). Baca file ini penuh sebelum menulis kode.

## 1. Proyek
Deckbuilder roguelike push-your-luck (Blackjack 21 + skor `Chips × Mult` + peta bercabang) di **LÖVE 11.x / Lua (LuaJIT)**. MVP: 1 Act, 8 lantai, 1 Boss. Resolusi virtual tetap 1280x720; ukuran window dipilih pemain lewat Settings; tidak ada layout fluid.

## 2. Sumber kebenaran (urutan prioritas)
1. `spec/RULES.md` — aturan normatif (MUST/SHOULD, dengan ID `R-xxx`).
2. `data/*.json` — semua angka dan definisi (kartu, relic, musuh, map, config). **Jangan hardcode angka di kode.**
3. `tests/scoring_cases.json` — golden test; implementasi HARUS menghasilkan nilai persis ini.
4. `GDD v1.1` (narasi) — hanya konteks. Jika bertentangan dengan 1–3, ikuti 1–3.

Jika aturan ambigu atau tidak ada: **jangan menebak diam-diam**. Tulis pertanyaan di `docs/OPEN_QUESTIONS.md`, pilih opsi paling sederhana, dan tandai di kode dengan `-- TODO(spec):`.

## 3. Arsitektur (wajib)
- `core/` = **Lua murni, DILARANG memakai `love.*`**. Harus bisa dijalankan `luajit`/`lua` tanpa jendela.
- `states/` dan `ui/` boleh memakai `love.*` dan hanya memanggil API `core/`.
- Data dimuat dari `data/*.json` lewat `lib/json.lua` (rxi/json.lua, MIT). Ini menggantikan `data/*.lua` di draf GDD.
- Semua acak lewat satu objek `RNG` ber-seed (`core/rng.lua`). DILARANG memanggil `math.random` langsung.
- Hanya ada SATU fungsi skor: `Scoring.compute(table, relics, ctx)`. Tidak boleh ada rumus damage lain.
- Pisahkan **definisi** kartu (data JSON) dari **instance** kartu (`{uid, def, chipBonus}`).
- Relic dan efek kartu diproses lewat event bus (`core/events.lua`), bukan `if` bertebaran di `battle.lua`.

Struktur folder:
```
main.lua  conf.lua
core/   rng deck battle scoring events relic_manager enemy_ai run
data/   cards.json relics.json enemies.json map.json config.json
states/ menu relic_pick map battle_view reward shop rest game_over victory
ui/     button tooltip bar card_view float_text
lib/    push.lua flux.lua json.lua
tools/  sim.lua reference_scoring.py
tests/  run.lua scoring_cases.json
```

## 4. Perintah
```
love .                                              # jalankan game
luajit tests/run.lua                                # unit test core (harus hijau sebelum commit)
luajit tools/sim.lua --battles 10000 --bot standard --seed 1   # simulator balancing
python3 tools/reference_scoring.py                  # validasi golden test terhadap oracle Python
```

## 5. Aturan kerja
- Kerjakan task sesuai urutan di `TASKS.md`. Satu task = satu commit. Jangan lompat ke UI sebelum Gate M1 lolos.
- Setiap perubahan aturan di `core/` harus punya test. Test baru yang menyangkut skor ditambahkan ke `tests/scoring_cases.json` **dan** diverifikasi dengan `reference_scoring.py`.
- Jangan ubah angka di `data/*.json` tanpa alasan dari hasil simulator; catat alasannya di commit message.
- Jangan tambah dependensi baru di luar `push`, `flux`, `json`. **`bump` dilarang** (tidak dipakai).
- Komentar kode singkat; nama fungsi mengikuti istilah di `RULES.md` (`hit`, `peek`, `stand`, `bust`, `perfect`, `guard`, `squeeze`).
- UI placeholder dulu (kotak + teks). Jangan menghabiskan waktu di aset sebelum Gate M3.

## 6. Yang DILARANG
- `love.*` di `core/`.
- Rumus skor di luar `Scoring.compute`.
- Angka balance hardcode di Lua.
- Menambah kartu/relic/musuh di luar `data/*.json`.
- Memasukkan relic `mvp:false` ke pool MVP.
- Mengubah `RULES.md` tanpa diminta; usulkan lewat `docs/OPEN_QUESTIONS.md`.

## 7. Definition of Done (MVP)
Lihat `TASKS.md` bagian akhir. Ringkas: 1 run penuh menu → Victory/Game Over tanpa crash, semua test hijau, simulator menghasilkan laporan, Bust Chance dan Score Breakdown tampil di UI.
