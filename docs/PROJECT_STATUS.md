# Project Nexus — Project Status

## Current state

- Current phase: **15.3 — Combat turn and restart safety**.
- Phase status: **COMPLETED** on 2026-12-14 after full regression, Python
  simulation, UI flow, responsive layout audit, runtime overlay capture, and a
  Windows release re-export.
- Level 1 remains an offline Godot 4.3 game with the existing three factions,
  card catalogue, combat engine, AI, collection, decks, economy, progression,
  and local persistence.
- Phases 13–15.3 changed presentation, layout, and combat UI affordances only.
  They did not change gameplay rules, combat validation, AI decisions, card
  data, or economy probabilities.

## Phase 15.2–15.3 delivery

- `CardView` now draws the angular NEXUS frame: chamfered inner faction
  octagon, chevron header band, framed art window with rarity ticks, diamond
  footer notch, chamfer-aligned brackets, and selected/legendary outlines.
  Badges use the skewed `UITheme.angular_style()` plate; buttons use an 8 px
  radius. Rarity border colours are unchanged (`#a9b4c6`, `#4a8dff`,
  `#b05cff`, `#ffcf5c`).
- FIN DE TURNO is enabled during an active match, including while an action
  animation is resolving. Pressing it off-turn or mid-action reports the reason
  in the status line instead of doing nothing. It is disabled only once the
  match has ended.
- REINICIAR now opens a confirmation overlay ("Se perderá el progreso de esta
  partida") with CANCELAR and SÍ, REINICIAR. The overlay blocks board input and
  fits 720×1280; REVANCHA after the end banner still restarts directly.
- Restarting invalidates an in-flight AI coroutine through a run token, so a
  pending enemy turn cannot act on the freshly restarted match.
- Card, unit, and font sizes approved in phases 14–15.1 were not reduced.

## Phase 15.1 delivery

- Fixed the portrait collection regression: the card grid column now expands
  vertically, so its scroll keeps real height at 720×1280 instead of collapsing
  to 0 px. The stacked portrait layout keeps three columns and a readable
  preview.
- Removed the separate combat footer row and moved REGISTRO/AJUSTES into the
  hand action column. With both boards populated, the full combat column now
  ends at 1268 px inside the 1280 px logical viewport; no control leaves the
  screen and the hand keeps its height and width.
- Added regression coverage for the collection scroll height, populated
  battleboards, reachable log/settings buttons, and hand dimensions.
- The layout audit now populates the combat board before checking overflow and
  reports collection/combat scroll collapses.
- Added native 720×1280 portrait captures (`phase15_portrait_*.png`) to the
  screenshot QA, including a genuine portrait aspect check.
- Card, unit, and font sizes approved in phases 14–15 were not reduced.

## Phase 15 delivery

- Collection cards render at 1.52× on desktop and 1.24× in portrait, up from
  the previous 0.60× scale (about 2.5× larger), with responsive column count
  and centered placement. Portrait stacks the grid above the preview and uses
  three columns on the 720 px canvas.
- Combat hand cards use scale 1.5 (previously 0.70), about 2.1× their previous
  rendered size. Hand and board rows scroll horizontally when needed.
- Battlefield units are larger and show attack and health in prominent badges
  without requiring the player to open an inspection view.
- Shared typography remains at its validated 1.16 scale to preserve layout;
  card text grows with card scale and battlefield stats use larger labels.

## Phase 14 delivery

- Increased shared UI font sizing and enlarged card presentation in menus,
  collection, hand, battlefield, detail overlays, and pack reveals.
- Reduced dark tint layers over battlefield units and card illustrations.
- Pack opening now shows one complete enlarged card at a time, with previous
  and next controls plus a route to the pack summary.
- Adjusted the collection preview width to fit the 720 px portrait canvas.
- Manual asset paths are documented in `docs/UI_VISUAL_SYSTEM.md`.

## Phase 13 delivery

- Central UI design system: palette, faction/rarity/type tokens, typography,
  shared panels, buttons, and icons.
- Data-driven card face used in hand, collection, deck builder, pack reveals,
  and enlarged-card views. All 50 catalogue cards resolve to original art.
- Redesigned main menu, battlefield, commander panels, unit rows, collection,
  deck builder, pack store/reveal, missions, profile, and result presentation.
- Combat feedback for draw, summon, attack, damage, healing, shields, buffs,
  technology, destruction, turn changes, and victory/defeat.
- Persistent visual-effects, reduced-motion, and volume settings.
- Original procedural art and bundled Rajdhani font with OFL license.
- Portrait-first layout with responsive desktop expansion and 48 px control
  target checks.

## Phase gates

| Subphase | Status | Evidence |
|---|---|---|
| 13.0 Visual audit and architecture | COMPLETED | Existing scenes, UI scripts, JSON card source, and engine integration reviewed. |
| 13.1 Design system and components | COMPLETED | `UITheme`, overlays, settings, and reusable UI pieces. |
| 13.2 Card system and artwork | COMPLETED | 50/50 cards have art; card view checks across four rarities. |
| 13.3 Battlefield | COMPLETED | Runtime combat captures; engine-backed UI flow retained. |
| 13.4 Animations and effects | COMPLETED | Event-driven feedback and FX/reduced-motion controls. |
| 13.5 Main menu and metagame | COMPLETED | Runtime captures for menu, collection, decks, packs, and missions. |
| 13.6 Responsive integration | COMPLETED | Layout audit passed at 720×1280, 874×1280, and 1080×1280. |
| 13.7 QA and regression | COMPLETED | 398 GDScript, 12 Python, 17 UI-flow checks, 13 screenshot checks passed; scene transitions are covered. |
| 14.0 Readability and card presentation | COMPLETED | 405 GDScript tests, 12 Python tests, 17 UI-flow checks, 0 layout issues at three widths, and 13 runtime screenshots passed. |
| 15.0 Large-format collection and combat cards | COMPLETED | 407 GDScript tests, 12 Python tests, 17 UI-flow checks, 0 layout issues at three widths, and 13 runtime screenshots passed. |
| 15.1 Portrait layout hardening | COMPLETED | 419 GDScript tests, 12 Python tests, 17 UI-flow checks, 0 populated-layout issues at three widths, and 16 runtime screenshots (3 native 720×1280 portrait) passed. |
| 15.2 Angular card frame restyle | COMPLETED | `CardView` double frame (rarity + faction chamfer), header band, art frame, footer notch, and angular badges; 432 GDScript tests, 12 Python tests, 17 UI-flow checks, 0 layout issues, and 16 screenshot checks passed. |
| 15.3 Combat turn and restart safety | COMPLETED | FIN DE TURNO stays enabled during an active match and explains off-turn/busy presses; REINICIAR asks for confirmation in an in-game overlay; 439 GDScript tests, 12 Python tests, 17 UI-flow checks, 0 layout issues, 16 screenshot checks, and a 720×1280 overlay capture passed. |

## Screenshots and technical notes

Runtime captures are in `tools/screenshots/phase13_*.png` (desktop logical
width) and `tools/screenshots/phase15_portrait_*.png` (native 720×1280 logical
portrait); their QA results are in `tools/reports/phase13_screenshots.json`.
Components, art source, engine/UI boundary, accessibility settings, and
verification tools are documented in `docs/UI_VISUAL_SYSTEM.md`.

## Limitations

- The screenshot runner captures the game running in Godot and exercises real
  UI handlers/engine state. It is not a full human playtest.
- No physical Android device or emulator was attached for this phase. Android
  portrait/touch readiness was checked through project configuration and
  logical layout/touch-target audits, not device interaction.
- The Windows export is regenerated from the Phase 15.3 source on 2026-12-14.
  The Android debug artifact remains the phase 11 build; neither artifact was
  published.
- Card illustrations are original procedural production placeholders rather
  than commissioned final artwork.
- Pack reveal and battlefield visuals were checked through runtime screenshots;
  physical mobile device testing is still not available.

## Next

Phase 15.3 is closed. Level 1 has no further planned implementation phase; any
future work should be scoped as a new phase after the project owner's design
decisions. Visual references supplied by the project owner live in
`docs/reference/` (documentation only, never exported).
