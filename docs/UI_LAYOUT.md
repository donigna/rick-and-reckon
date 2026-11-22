# UI Layout Specification — Risk & Reckon

**Virtual Resolution:** 1920 × 1080 (fixed)  
**Font:** `m6x11plus.ttf` only — **allowed sizes: 22, 33, 44**  
**Color Palette:** Defined in `ui/theme.lua` (`Theme.colors`)  
**Table Decoration:** Felt + rounded corners + center line — **Battle screen only**

---

## 1. Global Rect Helpers (`ui/layout.lua`)

```lua
Layout = {
  VIRTUAL_W = 1920,
  VIRTUAL_H = 1080,
  CENTER_X = 960,
  CENTER_Y = 540,

  -- Font sizes (ONLY these three)
  FS_SM = 22,
  FS_MD = 33,
  FS_LG = 44,

  -- Standard spacing
  GAP_SM = 12,
  GAP_MD = 24,
  GAP_LG = 36,
  GAP_XL = 48,

  -- Panel radii
  R_SM = 6,
  R_MD = 8,
  R_LG = 12,
  R_XL = 15,

  -- Card dimensions (from ui/card_view.lua)
  CARD_W = 200,
  CARD_H = 300,
  CARD_R = 6,
}
```

### Text Helpers (required)
```lua
-- Measure text width with current font
Layout.textWidth(str) -> number

-- Wrap text to max width, return lines table
Layout.wrapText(str, maxWidth, fontSize) -> {lines}

-- Truncate with ellipsis if exceeds maxWidth
Layout.truncate(str, maxWidth, fontSize) -> str
```

---

## 2. Battle Screen (`states/battle_view.lua`)

| Region | Rect (x, y, w, h) | Notes |
|--------|-------------------|-------|
| **Enemy Panel** | `(0, 0, 1920, 300)` | Full-width top panel |
| **Intent Box** | `(CENTER_X - 142.5, 30, 285, 240)` | Centered in enemy panel |
| **Enemy HP Bar** | *(from `EnemyBar`)* | Drawn inside enemy panel |
| **Table Area** | `(150, 330, 1620, 420)` | Felt + rounded corners + center line |
| **Table Label** | `(180, 300, —, —)` | "TABLE", FS_SM, text_muted |
| **Draw Pile** | `(180, 330+210-60=480, 120, 120)` | `tableX+30`, `tableY+tableH/2-60` |
| **Discard Pile** | `(150+1620-150=1620, 480, 120, 120)` | `tableX+tableW-150`, `tableY+tableH/2-60` |
| **Player Panel** | `(0, 780, 1920, 300)` | Full-width bottom panel |
| **Player Name/HP** | `(36, 784, —, —)` | "PLAYER" FS_LG bold gold; HP FS_MD light |
| **Player HP/Block Bars** | *(from `Bar` component)* | Positioned in player panel |
| **Peek Charges** | `(36, 885, —, —)` | "PEEK:" FS_LG gold; count FS_LG bold blue |
| **Bust Chance** | `(1590, 795, 300, 165)` | Right side, `Theme.drawBustChance` |
| **Total Value** | `(tableX+tableW/2-150=810, tableY+tableH+45=795, 300, 75)` | Centered below table |
| **Relics (Left)** | `(36, 330 + i*75, 72, 72)` | Stack vertical, 75px spacing |
| **Score Breakdown** | `(1440, 120, 450, 600)` | Shown on Stand, right side |
| **Action Buttons** | *(dynamic, see below)* | Hit / Stand / Peek / Send to Bottom |

### Action Buttons (Battle)
| Button | Rect | Theme |
|--------|------|-------|
| HIT | `(CENTER_X - 300, 930, 200, 72)` | Green |
| STAND | `(CENTER_X - 75, 930, 200, 72)` | Gold |
| PEEK | `(CENTER_X + 150, 930, 200, 72)` | Blue |
| SEND BOTTOM | `(CENTER_X + 375, 930, 200, 72)` | Purple |

> **Note:** Exact button positions derived from `BattleView:createButtons()` — all centered horizontally with `GAP_LG` spacing.

---

## 3. Reward Screen (`states/reward.lua`)

| Element | Rect | Font/Style |
|---------|------|------------|
| Title | `(0, 90, 1920, —)` | FS: 64→**FS_LG**, bold, gold, center |
| Subtitle "Rewards (pick 1)" | `(0, 310, 1920, —)` | **FS_MD**, muted, center |
| Gold | `(0, 255, 1920, —)` | **FS_LG**, bold, gold, center |
| Card Views (3) | `startX = CENTER_X - (3*(CARD_W+GAP_LG)-GAP_LG)/2`<br>`y = 370`<br>each `CARD_W × CARD_H` | Spaced `GAP_LG` |
| TAKE Buttons (3) | `x = same startX + i*(CARD_W+GAP_LG)`<br>`y = 710`<br>`210 × 72` | Green theme |
| SKIP Button | `x = CENTER_X - (210+100)/2`<br>`y = 710+72+40 = 822`<br>`310 × 72` | Blue theme |

---

## 4. Shop Screen (`states/shop.lua`)

| Element | Rect | Font/Style |
|---------|------|------------|
| Title | `(0, 90, 1920, —)` | **FS_LG**, bold, gold, center |
| Gold (top-left) | `(36, 90, —, —)` | **FS_LG**, bold, gold |
| "Cards for Sale" | `(0, 220, 1920, —)` | **FS_MD**, muted, center |
| Card Views (3) | `startX = CENTER_X - (3*(CARD_W+GAP_LG)-GAP_LG)/2`<br>`y = 270` | Spaced `GAP_LG` |
| Card Prices | Below each card, `CARD_W` wide | **FS_MD**, bold, gold, center |
| BUY Buttons (3) | Same x as cards, `y = 610`<br>`210 × 62` | Green theme |
| REMOVE CARD Button | `x = CENTER_X - (210+200)/2`<br>`y = 695`<br>`410 × 62` | Red theme |
| "Relic for Sale" | `(0, 780, 1920, —)` | **FS_MD**, muted, center |
| Relic Panel | `(CENTER_X - 300, 810, 600, 240)` | Rounded `R_XL`, border_gold |
| Relic Icon | `(CENTER_X, 810+60=870, —, —)` | Size 72 |
| Relic Name | `(panel.x, 810+120=930, 600, —)` | **FS_LG**, bold, gold, center |
| Relic Desc | `(panel.x+30, 810+195=1005, 540, —)` | **FS_MD**, light, center |
| BUY RELIC Button | `(CENTER_X - 210/2, 980, 210, 42)` | Purple theme |
| LEAVE SHOP Button | `(1920-240, 36, 210, 60)` | Panel theme |

### Remove Card Mode
| Element | Rect |
|---------|------|
| Instruction | `(0, 20, 1920, —)` | **FS_MD**, light, center |
| Deck Cards (max 5) | `startX = CENTER_X - (5*(CARD_W+18)-18)/2`<br>`y = 420` | Spaced 18px |
| REMOVE Buttons | Same x, `y = 420+CARD_H+12`<br>`150 × 54` | Red theme |
| CANCEL Button | `(CENTER_X - 120, y+78, 240, 60)` | Panel theme |

---

## 5. Elite Reward (`states/elite_reward.lua`)

| Element | Rect | Font/Style |
|---------|------|------------|
| Title | `(0, 80, 1920, —)` | 54→**FS_LG**, bold, gold, center |
| Coins | `(0, 160, 1920, —)` | **FS_MD**, gold, center |
| "Choose a Relic:" | `(0, 240, 1920, —)` | **FS_LG**, bold, gold, center |
| Relic Panels (3) | `startX = CENTER_X - (3*300 + 2*48)/2`<br>`y = 500`<br>`300 × 330` | Spaced 48px |
| Relic Icon | `(panel.x + 150, 575, —, —)` | Size 84 |
| Relic Name | `(panel.x, 650, 300, —)` | **FS_LG**, bold, gold/white, center |
| Relic Desc | `(panel.x+24, 695, 252, —)` | **FS_MD**, muted, center |
| SELECTED Label | `(panel.x, panel.y+270, 300, —)` | **FS_MD**, bold, gold, center |
| CONFIRM Button | `(CENTER_X - 180, 880, 360, 84)` | Green theme |

---

## 6. Relic Pick (`states/relic_pick.lua`)

| Element | Rect | Font/Style |
|---------|------|------------|
| Title | `(0, 90, 1920, —)` | 54→**FS_LG**, bold, gold, center |
| Relic Panels (3) | `startX = CENTER_X - (3*300 + 2*48)/2`<br>`y = 420`<br>`300 × 330` | Spaced 48px |
| Relic Icon | `(panel.x + 150, 495, —, —)` | Size 84 |
| Relic Name | `(panel.x, 570, 300, —)` | **FS_LG**, bold, gold/white, center |
| Relic Desc | `(panel.x+24, 615, 252, —)` | **FS_MD**, muted, center |
| CONFIRM Button | `(CENTER_X - 180, 825, 360, 84)` | Green theme |

---

## 7. Rest (`states/rest.lua`)

| Element | Rect | Font/Style |
|---------|------|------------|
| Title "Campfire" | `(0, 90, 1920, —)` | 48→**FS_LG**, bold, gold, center |
| HP Display | `(0, 180, 1920, —)` | **FS_LG**, bold, green_light, center |
| HEAL Button | `(CENTER_X - 330 - 18, 270, 330, 78)` | Green theme |
| UPGRADE Button | `(CENTER_X + 18, 270, 330, 78)` | Blue theme |
| Mode Description | `(0, 375, 1920, —)` | **FS_MD**, light, center |
| Deck Title | `(0, 420, 1920, —)` | **FS_SM**, muted, center |
| Deck Cards (max 8) | `startX = CENTER_X - (n*(CARD_W+18)-18)/2`<br>`y = 480` | Spaced 18px |
| Selected Card Highlight | `card.x-6, card.y-6, CARD_W+12, CARD_H+12` | Blue_light @ 0.3, rounded 12 |
| CONFIRM Button | `(CENTER_X - 150, 870, 300, 78)` | Gold theme |
| Gold | `(0, 975, 1920, —)` | **FS_LG**, bold, gold, center |

---

## 8. Map (`states/map.lua` + `ui/map_layout.lua`)

### Constants (from `data/config.json → ui.map`)
| Constant | Value |
|----------|-------|
| `VIRTUAL_W` | 1920 |
| `VIRTUAL_H` | 1080 |
| `HEADER_H` | 140 |
| `FOOTER_H` | 140 |
| `MARGIN_TOP` | 100 |
| `MARGIN_BOTTOM` | 100 |
| `LANE_GAP` | 200 |
| `FLOOR_GAP` | 250 |
| `NODE_R` | 42 |
| `BOSS_R` | 56 |
| `NUM_LANES` | 5 |
| `NUM_FLOORS` | 8 |

### Computed Layout (via `MapLayout.compute`)
- `LANE_X[1..5]` — equally spaced, centered horizontally
- `FLOOR_Y[1..8]` — boss at top (marginTop + bossR), each floor down by `FLOOR_GAP`
- `VIEWPORT_H = VIRTUAL_H - HEADER_H - FOOTER_H = 800`
- Scrollable content height = `FLOOR_Y[1] + NODE_R + MARGIN_BOTTOM`

### Header (fixed, no scroll) — Scissor: `(0, 0, 1920, 140)`
| Element | Rect | Font/Style |
|---------|------|------------|
| Panel | `(0, 0, 1920, 140)` | bg_panel, border_dark |
| "EXPEDITION" | `(0, 18, 1920, —)` | **FS_LG**, bold, gold, center |
| "Floor X / 8" | `(0, 68, 1920, —)` | **FS_MD**, light, center |
| Path History | `(40, 104, 1840, —)` | **FS_SM**, muted, center |

### Map Content (scrolled) — Scissor: `(0, 140, 1920, 800)`
- Translate: `(0, HEADER_H - scrollY)`
- Connections: Lines between `LANE_X[lane]`, `FLOOR_Y[floor]`
- Nodes: Circles at `(LANE_X[lane], FLOOR_Y[floor])`
  - Radius: `NODE_R` (42) or `BOSS_R` (56)
  - Border width: 4 if chosen/available, else 2
  - Available indicator: Gold ring at `r+8`
  - Current pulse: Gold ring at `(r+12)*pulse`
  - Icon: FS_MD (24) or FS_LG (36) bold

### Footer (fixed, no scroll) — Scissor: `(0, 940, 1920, 140)`
| Element | Rect | Font/Style |
|---------|------|------------|
| Panel | `(0, 940, 1920, 140)` | bg_panel, border_light |
| "RUN STATUS" | `(0, 952, 1920, —)` | **FS_MD**, bold, gold, center |
| Stats Line | `(40, 1000, 1840, —)` | **FS_MD**, light, center |
| Scroll Hint | `(0, 1040, 1920, —)` | **FS_SM**, muted, center |

---

## 9. Main Menu (`states/menu.lua`)

| Element | Rect | Font/Style |
|---------|------|------------|
| Title Image | `(CENTER_X - 540, 80, 1080, —)` | If `assets/ui/mainmenu-title.png` exists |
| Title Text (fallback) | `(0, 410, 1920, —)` | 84→**FS_LG**, bold, gold, center |
| Subtitle | `(0, 330, 1920, —)` | **FS_MD**, light, center |
| Version | `(0, 1005, 1920, —)` | **FS_SM**, muted, center |
| START Button | `(CENTER_X - 175, 660, 350, 76)` | Green theme |
| SETTINGS Button | `(CENTER_X - 175, 760, 350, 76)` | Blue theme |
| QUIT Button | `(CENTER_X - 175, 860, 350, 76)` | Red theme |

> Button gap = `GAP_LG` (36) + `bh` (76) = 112 vertical spacing

---

## 10. Settings (`states/settings.lua`)

| Element | Rect | Font/Style |
|---------|------|------------|
| Title | `(0, 120, 1920, —)` | **FS_LG**, bold, gold, center |
| Subtitle | `(0, 205, 1920, —)` | **FS_MD**, muted, center |
| Resolution Dropdown | `(CENTER_X - 210, 300, 420, 64)` | Panel/blue theme |
| Dropdown Popup | `(same x, 300+64+4=368, 420, N*50)` | Items: **FS_MD** |
| FULLSCREEN Button | `(CENTER_X - 210, 388, 420, 64)` | Green/panel theme |
| CRT FILTER Button | `(CENTER_X - 210, 476, 250, 64)` | Green/panel theme |
| RESET CRT Button | `(CENTER_X + 210 - 160, 476, 160, 64)` | Muted theme |
| CRT Sliders (4) | `startY = 476+64+16 = 556`<br>`each: (CENTER_X - 210, startY + i*68, 420, 68)` | **FS_MD** labels, **FS_SM** values |
| BACK Button | `y = crtY + 40 + 64 + (enabled ? 4*68+20 : 36)`<br>`(CENTER_X - 210, y, 420, 64)` | Red theme |

---

## 11. Victory / Game Over (`states/victory.lua`, `states/game_over.lua`)

| Element | Rect | Font/Style |
|---------|------|------------|
| Title | `(0, 120, 1920, —)` | 108→**FS_LG**, bold, gold/red, center |
| Subtitle | `(0, 240, 1920, —)` | **FS_LG**, green/red, center |
| Summary Lines | `x = CENTER_X - 450`<br>`y = 360 + i*45`<br>`w = 900` | **FS_MD**, white, left |
| "Final Deck:" | `(CENTER_X - 450, y+30, 900, —)` | **FS_SM**, muted, left |
| Deck List | `(CENTER_X - 450, y+75, 900, —)` | **FS_SM**, light, left |
| MAIN MENU Button | `(CENTER_X - 150, 750, 300, 84)` | Blue theme |
| QUIT Button | `(CENTER_X - 150, 855, 300, 84)` | Red theme |

---

## 12. Layout Tests (`tests/layout_test.lua`)

The following **must pass** (added to `tests/run.lua`):

### 12.1 Rect Intersection Tests
- No two UI rects on the same screen overlap (except intentional layering: tooltips, float text, selection highlights).
- For each screen, collect all rects → assert `not Layout.rectsIntersect(a, b)` for all pairs.

### 12.2 Off-Screen Tests
- All rects satisfy: `x >= 0`, `y >= 0`, `x + w <= VIRTUAL_W`, `y + h <= VIRTUAL_H`.
- Exception: Scrolled map content (nodes/connections) — only visible portion checked.

### 12.3 Text Overflow Tests
- For every `love.graphics.printf` / `print` call:
  - Measure text with `Layout.textWidth` at declared font size.
  - Assert `textWidth <= rectWidth` (or `VIRTUAL_W` for full-width centered).
  - If exceeded, `Layout.truncate` must be used in production code.

### 12.4 Extreme Cases
- **Min window:** 1280×720 (push scaling) — all rects scale proportionally, no clipping.
- **Max window:** 2560×1440 — same.
- **Longest relic name:** "Vampiric Chip" / "Safety Helmet" — fits in 300px panel at **FS_LG**.
- **Longest card name:** "Golden Ticket" — fits in `CARD_W` at **FS_MD**.
- **Max deck size:** 30 cards — Rest screen shows max 8, others scroll or paginate.
- **Max relics:** 6 — Battle left panel shows all at 75px spacing (max y = 330 + 5*75 = 705 < 780).

### 12.5 Font Size Compliance
- Every `Theme.setFont(size, ...)` call uses `size ∈ {22, 33, 44}`.
- Map: `Theme.getFont(size, style)` → assert size in allowed set.

### 12.6 Table Decoration Scope
- `Theme.drawTableBackground` called **only** in:
  - `BattleView:draw()` (table area)
  - `Menu:draw()` (full screen bg)
  - `Settings:draw()` (full screen bg)
  - `Victory:draw()`, `GameOver:draw()` (full screen bg)
  - `Reward:draw()`, `Shop:draw()`, `EliteReward:draw()`, `RelicPick:draw()`, `Rest:draw()`, `Map:draw()` — **full screen only**, not panels.

---

## 13. Migration Checklist (for implementation)

- [ ] Create `ui/layout.lua` with all rects + text helpers
- [ ] Battle: replace all hardcoded coords with `Layout.Battle.*`
- [ ] Reward: replace with `Layout.Reward.*`
- [ ] Shop: replace with `Layout.Shop.*`
- [ ] Elite Reward: replace with `Layout.EliteReward.*`
- [ ] Relic Pick: replace with `Layout.RelicPick.*`
- [ ] Rest: replace with `Layout.Rest.*`
- [ ] Map: already uses `ui/map_layout.lua` → verify constants match
- [ ] Menu: replace with `Layout.Menu.*`
- [ ] Settings: replace with `Layout.Settings.*`
- [ ] Victory/GameOver: replace with `Layout.EndScreen.*`
- [ ] Update all `Theme.setFont` calls to use `Layout.FS_SM/MD/LG`
- [ ] Add `tests/layout_test.lua` with sections 12.1–12.6
- [ ] Wire into `tests/run.lua`
- [ ] Run `love . --snapshot` (contact sheet) → verify 0 violations

---

## 14. Contact Sheet (`love . --snapshot`)

When implemented, the snapshot command should:
1. Visit each screen in order: Menu → Settings → Relic Pick → Map → Battle → Reward → Shop → Elite Reward → Rest → Victory → Game Over
2. Capture PNG at 1920×1080 virtual resolution
3. Save to `snapshots/<screen>_<timestamp>.png`
4. Run `layout_test.lua` programmatically and print violations to console

> **Headless note:** If `love .` cannot open a window (CI/headless), the test runner must still execute `layout_test.lua` and report violations. Screenshots are optional but recommended for local review.