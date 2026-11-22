# Asset Credits

All visual and audio assets in this project are **procedurally generated at runtime** using LÖVE's `love.graphics` and `love.sound` APIs. No external image, font, or sound files are used.

## Procedural Assets (Generated via Code)

| Asset Category | Description | Generator | License |
|----------------|-------------|-----------|---------|
| **Card Display** | Card frames, suit symbols (♥♦♣♠), rank numbers, special icons (Feather, Heavy Iron, Glass, Eraser, Golden Ticket, Dud, Ace), Glass crack overlay, upgrade star badge (+6) | `ui/theme.lua` → `Theme.drawCardIcon()`, `Theme.drawSuit()`, `Theme.drawGlassCrack()`, `Theme.drawUpgradeMarker()` | CC0 (Generated) |
| **Relic Icons (6 MVP)** | Lucky Seven (golden 7 + sparkles), Pair Power (overlapping cards + =), Underdog Badge (shield + down arrow), Safety Helmet (hard hat + reflector), Loaded Dice (d6 showing 6), Vampiric Chip (purple chip + bat wings + heart) | `ui/theme.lua` → `Theme.drawRelicIcon()` | CC0 (Generated) |
| **Enemy Intent Icons** | Attack (sword), Heavy Attack (axe + double lines), Squeeze (vice/clamp + arrows), Curse (skull + teeth) | `ui/theme.lua` → `Theme.drawIntentIcon()` | CC0 (Generated) |
| **Table Background** | Dark green felt with subtle grid pattern, center line, gold corner accents | `ui/theme.lua` → `Theme.drawTableBackground()` | CC0 (Generated) |
| **UI Panels** | Rounded rectangles with borders (dark panel, gold border variants) | `ui/theme.lua` → `Theme.drawPanel()` | CC0 (Generated) |
| **Buttons** | Themed action buttons: HIT (green), PEEK (blue), STAND (gold), SEND DOWN (purple), plus generic variants | `ui/button.lua` + `ui/theme.lua` → `Theme.drawButton()` | CC0 (Generated) |
| **Bust Chance Panel** | Color-coded percentage (green/yellow/red), progress bar, label | `ui/theme.lua` → `Theme.drawBustChance()` | CC0 (Generated) |
| **Fonts** | System default font (love.graphics.newFont) at various sizes (12-72pt) | LÖVE built-in | Built-in |
| **Sound Effects** | Procedurally generated via `love.sound.newSoundData`: draw_card (pitch varies by deck size), bust (noise burst), attack (scaled tone), perfect (major triad), victory (ascending), defeat (descending), heal (soft chime), gold (coin chime), button_click (click) | `ui/sfx.lua` → `SFX.new()` | CC0 (Generated) |

## Third-Party Libraries (MIT Licensed)

| Library | Purpose | Source | License |
|---------|---------|--------|---------|
| **rxi/json.lua** | JSON parsing for data/*.json | https://github.com/rxi/json.lua | MIT |
| **push.lua** | Virtual resolution handling | https://github.com/Ulydev/push | MIT |
| **flux.lua** | Tweening/easing for animations | https://github.com/rxi/flux | MIT |

## Summary

- **All game assets (graphics, UI, sound) are 100% procedurally generated** — no external asset files required.
- **All code-generated assets are CC0** (public domain equivalent) — free to use, modify, distribute.
- **Third-party libraries** are MIT licensed and included in `lib/`.