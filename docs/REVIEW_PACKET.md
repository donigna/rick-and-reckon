# REVIEW_PACKET.md

Dokumen bukti mentah implementasi proyek Risk & Reckon.

---

## 1. STATUS

- **Versi LÖVE**: LÖVE 11.5 r2 (Windows x64)
- **OS**: Microsoft Windows NT 10.0.26200.0 (Windows 11)
- **Commit Terakhir (`git log --oneline -n 15`)**:
```
b875deb UI: pixel-notched 3D buttons, m6x11plus font, map line colors
a43af4a feat(settings): T16b implement Settings screen, presets, fullscreen toggle, persistence
cd55308 docs: tambahkan T16b Settings dan spesifikasi resolusi virtual tetap
a6ee80b Fix: card_view.lua handle ace chips 'counted_value' string
a23ab9e v1.2 + T09/T10: Gate M1 pass (5/6) + UI placeholder state machine
88d6253 Fix v1.2 implementation bugs and reporting
a91d829 T08b: Add play_cli.lua for CLI playtesting
62ca9be v1.2: Implement Closeness Ramp (R-025, R-026) and Enemy Scale (R-074) as defaults
4e7c65e S3: Difficulty Calibration (R3 Curam, enemy scale 1.0-1.3)
8bbba6f S2: Reward Curve Variants (bot=standard, no relic, 3k battles × 3 seeds)
ca458e2 S1: Threshold Sweep T=12..21 (no relic, starting deck)
0e4a070 S0: Fix experiment infrastructure — pass config to battle, apply exp damage to enemy HP
8199e56 E5: E4 + Lucky Seven +0.5 Mult (E5 = E4 + LuckySeven addMult +0.5)
e61fb3a E4: E2+E3 combined (Enemy ×1.5 + Closeness Ramp)
b591752 E3: Closeness Ramp (≤17 ×1, 18 ×1.25, 19 ×1.5, 20 ×2, 21 Perfect ×3)
```
- **Git Status (`git status`)**:
```
On branch master
Changes not staged for commit:
  modified:   data/config.json
  modified:   data/enemies.json
  modified:   data/map.json
  modified:   data/relics.json
  modified:   main.lua
  deleted:    prompts/AGENTS.md
  deleted:    prompts/GAMEDESIGN_1.1.md
  deleted:    prompts/TASKS.md
  deleted:    prompts/data/cards.json
  deleted:    prompts/data/config.json
  deleted:    prompts/data/enemies.json
  deleted:    prompts/data/map.json
  deleted:    prompts/data/relics.json
  deleted:    prompts/promptlog
  deleted:    prompts/spec/RULES.md
  deleted:    prompts/tests/scoring_cases.json
  deleted:    prompts/tools/reference_scoring.py
  modified:   spec/RULES.md
  modified:   states/battle_view.lua
  modified:   states/menu.lua
  modified:   states/relic_pick.lua
  modified:   states/settings.lua
  tools/sim.lua
  modified:   ui/bar.lua
  modified:   ui/card_view.lua
  modified:   ui/float_text.lua
  modified:   ui/theme.lua

Untracked files:
  assets/
  core/map_gen.lua
  data/config.json.bak
  fix.py
  fix_sim.py
  lib/flux.lua
  lib/push.lua
  old prompts/
  prompts 1.2/
  shaders/
  sim_backup.lua
  states/elite_reward.lua
  states/game_over.lua
  states/rest.lua
  states/reward.lua
  states/shop.lua
  states/victory.lua
  tools/sim.lua.bak
  tools/sim.lua.new
  ui/map_layout.lua
  ui/screen_shake.lua
  ui/sfx.lua
```

---

## 2. OUTPUT MENTAH

### a. `luajit tests/run.lua 2>&1 | tail -n 20`
```
=== Running T01 Tests: Setup, DataLoader, RNG ===
=== Running T02 Tests: Deck ===
=== Running T03 Tests: Scoring ===
=== Running T04 Tests: Battle Flow & Bust Chance ===
=== Running T05 Tests: Relic Manager & 6 MVP Relics ===
=== Running T06 Tests: Special Cards ===
=== Running T07 Tests: Enemy AI & Boss Phase ===
=== Running T08 Tests: Map Generation ===
=== Running T09 Tests: Elite Battle & Rewards ===
=== Running T16b Tests: Settings Logic ===
Result: 27787 passed, 0 failed
```

### b. `python3 tools/reference_scoring.py`
```
15/15 checks passed (battleFlowCases are verified by the Lua test suite)
```

### c. `luajit tools/sim.lua --battles 10000 --bot standard --seed 1`
```
=== Risk & Reckon v1.2 Simulator - 10000 battles x 3 seeds ===
Config: closenessRamp=ON enemyScale=hpx1.4 dmgx1.6
--------------------------------------------------------------------------------------------------------------
C:\msys64\ucrt64\bin\luajit.exe: tools/sim.lua:210: bad argument #1 to 'ipairs' (table expected, got nil)
stack traceback:
	[C]: in function 'ipairs'
	tools/sim.lua:210: in function 'simulateRun'
	tools/sim.lua:308: in function 'runRunSuite'
	tools/sim.lua:427: in main chunk
	[C]: at 0x7ff700651ff0
```

### d. `data/config.json` bagian `simTargets`, `closenessRamp`, `enemyScale`
```json
  "simTargets": {
    "_doc": "Gate M1 v1.2. Replaces v1.1 targets (peak-at-16-19 and cautious-vs-greedy gap were invalid).",
    "playerTurnsPerFight": [
      3,
      4
    ],
    "standardBotRunWinRate": [
      0.4,
      0.65
    ],
    "adaptiveMinusBestFixedBotRunWinRate": 0.08,
    "noBotAbove": 0.9,
    "ordering": "adaptive > standard >= cautious or greedy within 12 points; greedy must not be below 15% run win rate",
    "edptPlateau": "EDPT(T=17) and EDPT(T=19) each >= 89% of EDPT(T=15); EDPT(T=21) <= 70% of max",
    "relicLift": [
      0.05,
      0.4
    ],
    "relicLiftDoc": "Measured with the bot that can trigger the relic. Utility relics (Helmet, Vampiric, Loaded Dice) are judged by HP lost per fight or win rate, not damage.",
    "bustRateStandard": [
      0.2,
      0.35
    ]
  },
  "closenessRamp": {
    "_doc": "Multiplicative factor by Total Value at Stand (non-Perfect, non-Underdog). Totals not listed = x1.",
    "18": 1.4,
    "19": 1.8,
    "20": 2.4
  },
  "enemyScale": {
    "hp": 1.4,
    "damage": 1.6,
    "_doc": "Global difficulty multipliers applied to every enemy at battle start (floor)."
  }
```

### e. `grep -rn "love\." core/`
```
(tidak ada output / exit status 1)
```

### f. `grep -rn "math.random" core/ states/`
```
core/battle.lua:302:      local roll = self.rng and self.rng:random() or math.random()
```

### g. `grep -rn "love.mouse.getPosition" states/ ui/`
```
(tidak ada output / exit status 1)
```

### h. `grep -rnE "TODO|FIXME|HACK|TODO\(spec\)" core/ states/ ui/`
```
(tidak ada output / exit status 1)
```

### i. 20 file `.lua` terbesar (jumlah baris, tanpa `lib/`)
```
 747  tests/run.lua
 581  states/settings.lua
 564  sim_backup.lua
 564  tools/sim.lua
 545  states/battle_view.lua
 540  ui/theme.lua
 535  states/map.lua
 400  core/map_gen.lua
 364  core/battle.lua
 361  states/shop.lua
 292  main.lua
 230  shaders/table_bg.lua
 228  states/rest.lua
 196  tools/play_cli.lua
 191  core/scoring.lua
 191  states/reward.lua
 181  states/elite_reward.lua
 170  states/relic_pick.lua
 165  ui/card_view.lua
 159  shaders/transition.lua
```

### j. Isi lengkap `docs/OPEN_QUESTIONS.md`
```markdown
# Open Questions & Design Decisions

Catatan keputusan ambigu / perbedaan antara GDD v1.1 dan RULES.md / data.

1. **Loaded Dice saat Draw Pile tersisa 1 kartu**:
   - Keputusan: Mengirim kartu ke dasar Draw Pile tetap membiarkan kartu tersebut di posisi 1 karena hanya ada 1 kartu. Peek flag di-clear per turn.
2. **Vampiric Chip sustain exploit**:
   - Mengikuti RULES.md R-009 dan data/relics.json (pulihkan 5 HP saat Perfect).
```

---

## 3. POTONGAN KODE ASLI

### a. Fungsi `Scoring.compute` (`core/scoring.lua:62`)
```lua
function Scoring.compute(tableCards, relics, ctx)
  local data = DataLoader.get()
  local cfg = data.config.battle
  local rampCfg = data.config.closenessRamp or {}
  ctx = ctx or {}
  local limit = ctx.bustLimit or cfg.bustLimit

  local tableNorm = normalizeTable(tableCards)
  local relicSet = normalizeRelics(relics)

  local totalValue, elevens = Scoring.counted(tableNorm, limit)

  local scoreLog = {}
  local baseChips = 0
  local bonusChips = 0
  local addMult = 0
  local mulMult = 1.0

  local aceLeft = elevens
  for _, c in ipairs(tableNorm) do
    local d = c.def
    local cardChips = 0
    if d.id == "ace" then
      if aceLeft > 0 then
        cardChips = 11
        aceLeft = aceLeft - 1
      else
        cardChips = 1
      end
    else
      cardChips = d.chips
    end
    cardChips = cardChips + (c.chipBonus or 0)
    baseChips = baseChips + cardChips
    table.insert(scoreLog, { source = d.name or d.id, kind = "chips", amount = cardChips })

    if (d.addMult or 0) > 0 then
      addMult = addMult + d.addMult
      table.insert(scoreLog, { source = d.name or d.id, kind = "addMult", amount = d.addMult })
    end
    if (d.mulMult or 1) ~= 1 then
      mulMult = mulMult * d.mulMult
      table.insert(scoreLog, { source = d.name or d.id, kind = "mulMult", amount = d.mulMult })
    end
  end

  -- Relic bonuses (Phase 1 / MVP)
  if relicSet["lucky_seven"] then
    local hasSeven = false
    for _, c in ipairs(tableNorm) do
      if c.def.id ~= "ace" and c.def.value == 7 then
        hasSeven = true
        break
      end
    end
    if hasSeven then
      addMult = addMult + 1
      table.insert(scoreLog, { source = "Lucky Seven", kind = "addMult", amount = 1 })
    end
  end

  if relicSet["pair_power"] then
    local ranks = {}
    local hasPair = false
    for _, c in ipairs(tableNorm) do
      local r = c.def.rank
      if r ~= nil then
        if ranks[r] then
          hasPair = true
          break
        end
        ranks[r] = true
      end
    end
    if hasPair then
      bonusChips = bonusChips + 15
      table.insert(scoreLog, { source = "Pair Power", kind = "chips", amount = 15 })
    end
  end

  local chipsTotal = baseChips + bonusChips

  -- Perfect check (R-021, R-024)
  local perfect = (totalValue == cfg.perfectValue)
  if limit < cfg.perfectValue then
    perfect = false
  end

  local perfectMult = cfg.perfectMult
  if relicSet["extended_limit"] then
    perfectMult = 2
  end

  -- R-025, R-026: Closeness Ramp (applied at Stage 4, multiplicative on MulFactor)
  -- Only for non-Perfect, non-Underdog stands. Ramp, Perfect, and Underdog are mutually exclusive.
  local underdogActive = relicSet["underdog_badge"] and totalValue <= 15

  if perfect then
    mulMult = mulMult * perfectMult
    table.insert(scoreLog, { source = "Perfect", kind = "mulMult", amount = perfectMult })
  elseif underdogActive then
    -- R-022: Underdog and Perfect MUST NOT be active together
    mulMult = mulMult * 2.5
    table.insert(scoreLog, { source = "Underdog Badge", kind = "mulMult", amount = 2.5 })
  else
    -- R-025: Closeness Ramp from config
    local rampMult = rampCfg[tostring(totalValue)]
    if rampMult and rampMult ~= 1 then
      mulMult = mulMult * rampMult
      table.insert(scoreLog, { source = "Closeness Ramp", kind = "mulMult", amount = rampMult })
    end
  end

  local multTotal = 1 + addMult
  local damage = math.floor(chipsTotal * multTotal * mulMult + 1e-9)
  local block = math.floor(totalValue / cfg.guardDivisor)

  return {
    totalValue = totalValue,
    chips = chipsTotal,
    addMult = multTotal,
    mulMult = mulMult,
    perfect = perfect,
    damage = damage,
    block = block,
    scoreLog = scoreLog
  }
end
```

### b. Fungsi `hit`, `stand`, dan penanganan `bust` di `core/battle.lua`
- `Battle:hit` (`core/battle.lua:149`):
```lua
function Battle:hit(specificCard)
  if not self:canHit() and not specificCard then
    return nil, "cannot_hit"
  end

  local card = specificCard or self.deck:draw()
  if not card then
    return nil, "no_cards"
  end

  self.peekedCard = nil
  self.peeked = false

  table.insert(self.table, card)
  self.events:emit("onDraw", card, self)

  local total = self:getTotalValue()
  if total > self.bustLimit then
    -- Trigger onBust before finalizing
    local bustCtx = {
      card = card,
      totalValue = total,
      canceled = false
    }
    self.events:emit("onBust", bustCtx)

    if bustCtx.canceled then
      self.busted = false
      self.turnEnds = false
      return card, "bust_canceled"
    else
      self:handleBust()
      return card, "busted"
    end
  end

  return card, "ok"
end
```

- `Battle:stand` (`core/battle.lua:217`):
```lua
function Battle:stand()
  if not self:canStand() then
    return nil, "cannot_stand"
  end

  local ctx = { bustLimit = self.bustLimit }
  local score = Scoring.compute(self.table, self.relics, ctx)

  self.player.block = score.block
  self.enemy.hp = math.max(0, self.enemy.hp - score.damage)

  -- Golden Ticket check (R-053): +12 coins per golden ticket still in Table
  for _, c in ipairs(self.table) do
    if c.def.id == "golden_ticket" then
      self.player.coins = self.player.coins + 12
    end
  end

  self.events:emit("onStand", score, self)
  if score.perfect then
    self.events:emit("onPerfect", score, self)
  end

  self.turnEnds = true
  if self.enemy.hp <= 0 then
    self.state = "won"
    self.events:emit("onBattleEnd", "win", self)
  else
    self.state = "enemy_turn"
  end

  return score
end
```

- `Battle:handleBust` (`core/battle.lua:251`):
```lua
function Battle:handleBust()
  self.busted = true
  self.turnEnds = true
  self.player.block = 0
  self.state = "enemy_turn"
end
```

### c. Penanganan kartu Eraser, Glass, dan Feather
- **Eraser** (`core/battle.lua:92`):
```lua
  self.events:on("onDraw", function(card, battle)
    if card.def.id == "eraser" then
      local n = #battle.table
      if n >= 2 then
        local removed = table.remove(battle.table, n - 1)
        battle.deck:discard(removed)
      end
    end
  end, 10)
```
- **Glass Card Break & Exhaust (Feather)** (`core/battle.lua:297`):
```lua
function Battle:cleanUp()
  -- 1. Roll Glass Card break (25%)
  for i = #self.table, 1, -1 do
    local c = self.table[i]
    if c.def.id == "glass" then
      local roll = self.rng and self.rng:random() or math.random()
      if roll < 0.25 then
        -- Permanently destroy from player deck
        self.deck:removeCard(c.uid)
        table.remove(self.table, i)
      end
    end
  end

  -- 2. Move Table cards to Discard or Exhaust
  for _, c in ipairs(self.table) do
    if c.def.exhaust then
      self.deck:exhaust(c)
    else
      self.deck:discard(c)
    end
  end
  self.table = {}
...
```
*(Catatan: `feather` di `data/cards.json:116` memiliki properti `"exhaust": true`, sehingga ditangani oleh cabang `c.def.exhaust` di atas).*

### d. Penanganan relic Safety Helmet, Vampiric Chip, dan Loaded Dice
- **Safety Helmet, Vampiric Chip, Loaded Dice (event hooks)** (`core/relic_manager.lua:60`):
```lua
  -- onBattleStart
  battle.events:on("onBattleStart", function(b)
    uses["safety_helmet"] = 0
    if self:has("loaded_dice") then
      b.peekCharges = b.peekCharges + 2
    end
    if self:has("extended_limit") then
      b.bustLimitBase = 23
      b.bustLimit = 23
    end
  end, 20)

  -- onTurnStart
  battle.events:on("onTurnStart", function(b)
    b.relicState.loaded_dice_used_turn = false
  end, 20)

  -- onBust: Safety Helmet
  battle.events:on("onBust", function(ctx)
    if self:has("safety_helmet") and (uses["safety_helmet"] or 0) < 1 then
      uses["safety_helmet"] = 1
      ctx.canceled = true
      for i = #battle.table, 1, -1 do
        if battle.table[i] == ctx.card then
          table.remove(battle.table, i)
          break
        end
      end
      battle.deck:discard(ctx.card)
    end
  end, 20)

  -- onPerfect: Vampiric Chip
  battle.events:on("onPerfect", function(score, b)
    if self:has("vampiric_chip") then
      b.player.hp = math.min(b.player.maxHp, b.player.hp + 5)
    end
  end, 20)
```
- **Loaded Dice aksi `sendPeekToBottom`** (`core/battle.lua:199`):
```lua
function Battle:sendPeekToBottom()
  if not self.relicSet["loaded_dice"] then
    return false, "no_relic"
  end
  if self.relicState.loaded_dice_used_turn then
    return false, "already_used"
  end
  if not self.peeked or not self.peekedCard then
    return false, "not_peeked"
  end

  self.deck:sendTopToBottom()
  self.relicState.loaded_dice_used_turn = true
  self.peekedCard = nil
  self.peeked = false
  return true
end
```

### e. Intent Musuh, Fase Boss, Squeeze, dan Curse (`core/enemy_ai.lua:53`)
```lua
function EnemyAI:evaluatePattern()
  if self.def.phases then
    local hpPct = self.hp / self.maxHp
    local targetPhaseIndex = 1
    for i, phase in ipairs(self.def.phases) do
      if phase.when == "hp_pct_above_50" and hpPct > 0.5 then
        targetPhaseIndex = i
        break
      elseif phase.when == "hp_pct_at_or_below_50" and hpPct <= 0.5 then
        targetPhaseIndex = i
        break
      end
    end

    if targetPhaseIndex ~= self.currentPhaseIndex then
      self.currentPhaseIndex = targetPhaseIndex
      self.patternIndex = 1
    end

    return self.phasePatterns[self.currentPhaseIndex]
  else
    return self.pattern
  end
end

function EnemyAI:advanceIntent()
  local prevPhase = self.currentPhaseIndex
  local pattern = self:evaluatePattern()

  if self.def.phases and prevPhase ~= self.currentPhaseIndex then
    -- R-073: pattern index resets to 1 on phase change
    self.patternIndex = 1
  else
    self.patternIndex = (self.patternIndex % #pattern) + 1
  end

  self.intent = pattern[self.patternIndex]
  return self.intent
end

function EnemyAI:executeIntent(battle)
  local intent = self.intent
  if not intent then return end

  if intent.type == "attack" or intent.type == "heavy_attack" then
    local dmg = intent.damage or 0
    local unblocked = math.max(0, dmg - battle.player.block)
    battle.player.hp = math.max(0, battle.player.hp - unblocked)
  elseif intent.type == "squeeze" then
    local dmg = intent.damage or 0
    local unblocked = math.max(0, dmg - battle.player.block)
    battle.player.hp = math.max(0, battle.player.hp - unblocked)
    battle.squeezeDebuff = intent.bustLimitReduction or 2
  elseif intent.type == "curse" then
    local count = intent.count or 1
    local cardId = intent.addCard or "dud"
    for _ = 1, count do
      local dud = Deck.createInstance(cardId)
      battle.deck:addTemporaryToDraw(dud, true)
    end
  end
end
```

### f. `core/map_gen.lua`: Bagian yang menegakkan aturan R-081 (`core/map_gen.lua:337`)
```lua
    -- Check: each path from start to boss has >= minFightsPerPath fights
    -- Check: at least 1 reachable shop, 1 reachable rest
    -- Check: no consecutive blocked types on any path

    local startNodes = {grid[1][1], grid[1][3], grid[1][5]}
    local reachableShop = false
    local reachableRest = false

    local function dfs(node, fightCount, prevType)
        if node.type == NODE_TYPES.FIGHT then
            fightCount = fightCount + 1
        elseif node.type == NODE_TYPES.SHOP then
            reachableShop = true
        elseif node.type == NODE_TYPES.REST then
            reachableRest = true
        end

        -- Check consecutive blocked
        if CONSECUTIVE_BLOCKED[node.type] and prevType == node.type then
            return false
        end

        if node.type == NODE_TYPES.BOSS then
            return fightCount >= constraints.minFightsPerPath
        end

        for _, connId in ipairs(node.connections) do
            local nextNode = nodeById[connId]
            if nextNode and not dfs(nextNode, fightCount, node.type) then
                return false
            end
        end
        return true
    end

    for _, startNode in ipairs(startNodes) do
        if startNode and not dfs(startNode, 0, nil) then
            return false
        end
    end

    if not reachableShop or not reachableRest then
        return false
    end

    return true
```

### g. Tempat run menyimpan dan memulihkan dek, relic, HP, koin
*(Catatan: File `core/run.lua` tidak ada di proyek ini; state dikelola di objek `Game` pada `main.lua` dan disinkronkan antar state UI).*

- **Inisialisasi run baru** (`main.lua:99`):
```lua
function Game:startNewRun()
    local data = DataLoader.get()
    -- New RNG seed for new run
    self.rng = RNG.new(os.time())
    self.runSeed = self.rng.seed
    
    -- Reset player state
    self.player.hp = 70
    self.player.maxHp = 70
    self.player.coins = 0
    self.player.deck = {}
    for _, id in ipairs(data.config.startingDeck) do
        table.insert(self.player.deck, Deck.createInstance(id))
    end
    self.startingRelics = {}
    
    -- Recreate map state for fresh map generation
    self.states.map = Map.new(self)
end
```
- **Sinkronisasi setelah pertempuran selesai** (`states/battle_view.lua:277`):
```lua
function BattleView:afterBattleWin()
    -- Sync deck back to game
    self.game.player.deck = self.battle.deck.allCards
    self.game.player.hp = self.battle.player.hp
    self.game.player.block = self.battle.player.block

    if self.game.pendingBattleType == 'elite' then
        self.game:changeState('elite_reward')
    else
        self.game:changeState('reward')
    end
end
```

---

## 4. BATAS WAKTU YANG KAMU TAHU
Hal-hal yang [TIDAK DIVERIFIKASI] atau tidak pernah dijalankan/diuji:

1. **Build binary (.exe / stand-alone)**: [TIDAK DIVERIFIKASI] Tidak pernah dibuild menjadi paket `.exe` mandiri.
2. **Ukuran window selain 1280x720 dan 1920x1080**: Preset `1600x900` dan `2560x1440` di Settings [TIDAK DIVERIFIKASI] pada monitor beresolusi fisik terkait.
3. **Gameplay interaktif visual manual utuh dari awal sampai akhir**: [TIDAK DIVERIFIKASI] Hanya diuji via test unit headless (`tests/run.lua`), bot simulator battle tunggal, dan launch headless/background process love.
4. **`tools/sim.lua` saat ini**: Bermasalah/gagal dieksekusi (`tools/sim.lua:210: bad argument #1 to 'ipairs' (table expected, got nil)`) karena format `data/map.json` telah berubah ke v1.3 prosedural sementara `sim.lua` masih mengakses struktur lama `data.map.floors`.

---

## 5. DAFTAR DEVIASI

1. **`core/run.lua` tidak dibuat**:
   - *Spec/AGENTS.md*: Menyebutkan `core/run.lua` dalam struktur folder.
   - *Kondisi aktual*: State pemain (`deck`, `hp`, `coins`, `startingRelics`) dikelola langsung di instance `Game` dalam `main.lua` dan disinkronkan saat perpindahan state UI (`states/battle_view.lua`, `states/reward.lua`, dll.).
2. **`data/map.json` vs `tools/sim.lua`**:
   - `data/map.json` diubah menjadi skema konfigurasi generator prosedural (v1.3), sedangkan `tools/sim.lua` mengasumsikan array `data.map.floors`.
3. **Fallback `math.random()` di `core/battle.lua:302`**:
   - *Spec/AGENTS.md*: Dilarang memanggil `math.random` langsung di `core/`.
   - *Kondisi aktual*: Baris 302 memiliki fallback `local roll = self.rng and self.rng:random() or math.random()`.
4. **Deskripsi Relic di `data/relics.json`**:
   - Ditambahkan field `"description"` bahasa Indonesia pada entri relic agar UI dapat menampilkan teks penjelasan saat di-hover/di-render.
